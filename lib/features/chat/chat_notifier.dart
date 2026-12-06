import 'dart:async';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../../core/network/api_client.dart';
import '../../core/notifications/notification_service.dart';
import '../../core/server/server_notifier.dart';
import '../auth/auth_notifier.dart';
import 'chat_channel_storage.dart';
import 'models/channel.dart';
import 'models/message.dart';

class AppState {
  static bool isForeground = true;
}

class TypingUser {
  final String userId;
  final String username;
  final DateTime expiresAt;
  TypingUser(this.userId, this.username, this.expiresAt);
}

final chatProvider = StateNotifierProvider<ChatNotifier, ChatState>((ref) {
  final token = ref.watch(authProvider.select((s) => s.token));
  final userId = ref.watch(authProvider.select((s) => s.user?.id));
  final isAdmin =
      ref.watch(authProvider.select((s) => s.user?.isAdmin)) ?? false;
  final baseUrl = ref.watch(activeUrlProvider);
  return ChatNotifier(
    token: token,
    userId: userId,
    isAdmin: isAdmin,
    api: ref.read(apiClientProvider),
    baseUrl: baseUrl,
  );
});

class ChatState {
  final List<Channel> channels;
  final String currentChannelId;
  final Map<String, List<ChatMessage>> messagesByChannel;
  final Set<String> loadedChannels;
  final Set<String> mutedChannels;
  final Map<String, List<TypingUser>> typingByChannel;
  final ChatMessage? replyTo;
  final bool connected;
  final bool loading;
  final int onlineCount;
  final String? error;

  ChatState({
    this.channels = const [],
    this.currentChannelId = 'general',
    this.messagesByChannel = const {},
    this.loadedChannels = const {},
    this.mutedChannels = const {},
    this.typingByChannel = const {},
    this.replyTo,
    this.connected = false,
    this.loading = false,
    this.onlineCount = 0,
    this.error,
  });

  List<ChatMessage> get messages =>
      messagesByChannel[currentChannelId] ?? const [];

  Channel? get currentChannel {
    for (final c in channels) {
      if (c.id == currentChannelId) return c;
    }
    return null;
  }

  ChatMessage? get pinnedMessage {
    for (final m in messages) {
      if (m.pinned) return m;
    }
    return null;
  }

  bool get isCurrentMuted => mutedChannels.contains(currentChannelId);

  bool get canWriteInCurrent {
    final ch = currentChannel;
    if (ch == null) return false;
    if (ch.adminOnlyWrite && !isAdminFlag) return false;
    return true;
  }

  // hack to expose isAdmin via state - set by notifier
  bool isAdminFlag = false;

  List<TypingUser> typingInCurrent() {
    final list = typingByChannel[currentChannelId] ?? const [];
    return list.where((t) => t.expiresAt.isAfter(DateTime.now())).toList();
  }

  ChatState copyWith({
    List<Channel>? channels,
    String? currentChannelId,
    Map<String, List<ChatMessage>>? messagesByChannel,
    Set<String>? loadedChannels,
    Set<String>? mutedChannels,
    Map<String, List<TypingUser>>? typingByChannel,
    ChatMessage? replyTo,
    bool clearReply = false,
    bool? connected,
    bool? loading,
    int? onlineCount,
    String? error,
    bool clearError = false,
  }) =>
      ChatState(
        channels: channels ?? this.channels,
        currentChannelId: currentChannelId ?? this.currentChannelId,
        messagesByChannel: messagesByChannel ?? this.messagesByChannel,
        loadedChannels: loadedChannels ?? this.loadedChannels,
        mutedChannels: mutedChannels ?? this.mutedChannels,
        typingByChannel: typingByChannel ?? this.typingByChannel,
        replyTo: clearReply ? null : (replyTo ?? this.replyTo),
        connected: connected ?? this.connected,
        loading: loading ?? this.loading,
        onlineCount: onlineCount ?? this.onlineCount,
        error: clearError ? null : (error ?? this.error),
      )..isAdminFlag = isAdminFlag;
}

class ChatNotifier extends StateNotifier<ChatState> {
  final String? token;
  final String? userId;
  final bool isAdmin;
  final ApiClient api;
  final String baseUrl;
  final _storage = ChatChannelStorage();
  WebSocketChannel? _channel;
  StreamSubscription? _sub;
  Timer? _reconnectTimer;
  Timer? _typingCleanup;
  bool _disposed = false;

  ChatNotifier({
    required this.token,
    required this.userId,
    required this.isAdmin,
    required this.api,
    required this.baseUrl,
  }) : super(ChatState()) {
    state.isAdminFlag = isAdmin;
    _init();
  }

  Future<void> _init() async {
    if (token == null) return;
    state = state.copyWith(loading: true);
    final muted = await _storage.loadMuted();
    state = state.copyWith(mutedChannels: muted);
    await _loadChannels();
    final first =
        state.channels.isNotEmpty ? state.channels.first.id : 'general';
    state = state.copyWith(currentChannelId: first);
    await _loadHistory(first);
    _connect();
    _startTypingCleanup();
  }

  void _startTypingCleanup() {
    _typingCleanup?.cancel();
    _typingCleanup = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final now = DateTime.now();
      final map = <String, List<TypingUser>>{};
      bool changed = false;
      for (final entry in state.typingByChannel.entries) {
        final filtered =
            entry.value.where((t) => t.expiresAt.isAfter(now)).toList();
        if (filtered.length != entry.value.length) changed = true;
        if (filtered.isNotEmpty) map[entry.key] = filtered;
      }
      if (changed) {
        state = state.copyWith(typingByChannel: map);
      }
    });
  }

  Future<void> _loadChannels() async {
    try {
      final list = await api.getList('/channels');
      final channels = list
          .whereType<Map<String, dynamic>>()
          .map(Channel.fromJson)
          .toList();
      state = state.copyWith(channels: channels);
    } catch (_) {
      if (mounted) {
        state = state.copyWith(channels: [
          Channel(id: 'general', name: 'Общалка', isDefault: true),
          Channel(
              id: 'announcements',
              name: 'Объявления',
              adminOnlyWrite: true,
              isDefault: true),
          Channel(id: 'help', name: 'Помощь', isDefault: true),
          Channel(id: 'builds', name: 'Сборки', isDefault: true),
        ]);
      }
    }
  }

  Future<void> refreshChannels() async {
    await _loadChannels();
    if (!state.channels.any((c) => c.id == state.currentChannelId)) {
      final first = state.channels.isNotEmpty
          ? state.channels.first.id
          : 'general';
      state = state.copyWith(currentChannelId: first, clearReply: true);
      await _loadHistory(first);
    }
  }

  Future<bool> createChannel({
    required String name,
    bool adminOnly = false,
    bool adminOnlyWrite = false,
  }) async {
    try {
      await api.postJson('/channels', {
        'name': name,
        'adminOnly': adminOnly,
        'adminOnlyWrite': adminOnlyWrite,
      });
      await refreshChannels();
      return true;
    } catch (e) {
      if (mounted) state = state.copyWith(error: e.toString());
      return false;
    }
  }

  Future<bool> updateChannel(
    String id, {
    String? name,
    bool? adminOnly,
    bool? adminOnlyWrite,
  }) async {
    try {
      await api.putJson('/channels/$id', {
        if (name != null) 'name': name,
        if (adminOnly != null) 'adminOnly': adminOnly,
        if (adminOnlyWrite != null) 'adminOnlyWrite': adminOnlyWrite,
      });
      await refreshChannels();
      return true;
    } catch (e) {
      if (mounted) state = state.copyWith(error: e.toString());
      return false;
    }
  }

  Future<bool> deleteChannel(String id) async {
    try {
      await api.deleteJson('/channels/$id');
      await refreshChannels();
      return true;
    } catch (e) {
      if (mounted) state = state.copyWith(error: e.toString());
      return false;
    }
  }

  Future<void> toggleMute(String channelId) async {
    final set = Set<String>.from(state.mutedChannels);
    if (set.contains(channelId)) {
      set.remove(channelId);
    } else {
      set.add(channelId);
    }
    state = state.copyWith(mutedChannels: set);
    await _storage.saveMuted(set);
  }

  Future<void> switchChannel(String channelId) async {
    if (channelId == state.currentChannelId) return;
    state = state.copyWith(currentChannelId: channelId, clearReply: true);
    if (!state.loadedChannels.contains(channelId)) {
      await _loadHistory(channelId);
    }
  }

  Future<void> _loadHistory(String channelId) async {
    try {
      final list =
          await api.getList('/history?channelId=$channelId&limit=1000');
      final messages = list
          .whereType<Map<String, dynamic>>()
          .map(ChatMessage.fromJson)
          .toList();
      if (!mounted) return;
      final merged = _mergeMessages(
        state.messagesByChannel[channelId] ?? [],
        messages,
      );
      state = state.copyWith(
        messagesByChannel: {...state.messagesByChannel, channelId: merged},
        loadedChannels: {...state.loadedChannels, channelId},
        loading: false,
      );
    } catch (e) {
      if (mounted) {
        state = state.copyWith(loading: false, error: e.toString());
      }
    }
  }

  List<ChatMessage> _mergeMessages(List<ChatMessage> a, List<ChatMessage> b) {
    final byId = <String, ChatMessage>{};
    for (final m in a) byId[m.id] = m;
    for (final m in b) byId[m.id] = m;
    return byId.values.toList()
      ..sort((x, y) => x.timestamp.compareTo(y.timestamp));
  }

  void _connect() {
    if (_disposed || token == null) return;
    final wsBase = baseUrl.startsWith('https://')
        ? baseUrl.replaceFirst('https://', 'wss://')
        : baseUrl.replaceFirst('http://', 'ws://');
    final uri = Uri.parse('$wsBase/ws?token=$token');
    try {
      _channel = WebSocketChannel.connect(uri);
      _sub = _channel!.stream.listen(
        (data) {
          try {
            final decoded = jsonDecode(data as String) as Map<String, dynamic>;
            _handleEvent(decoded);
          } catch (_) {}
        },
        onDone: _onDisconnect,
        onError: (_) => _onDisconnect(),
        cancelOnError: true,
      );
      if (mounted) {
        state = state.copyWith(connected: true, clearError: true);
      }
    } catch (_) {
      _onDisconnect();
    }
  }

  void _handleEvent(Map<String, dynamic> decoded) {
    final type = decoded['type'];
    if (type == 'message') {
      final msg =
          ChatMessage.fromJson(decoded['data'] as Map<String, dynamic>);
      _appendMessage(msg);
      _maybeNotify(msg);
    } else if (type == 'pin') {
      _applyPin(ChatMessage.fromJson(decoded['data'] as Map<String, dynamic>));
    } else if (type == 'unpin') {
      final data = decoded['data'] as Map<String, dynamic>;
      _applyUnpin(data['id'] as String, data['channelId'] as String);
    } else if (type == 'online') {
      state = state.copyWith(onlineCount: (decoded['count'] as num).toInt());
    } else if (type == 'typing') {
      _onTyping(
        decoded['channelId'] as String,
        decoded['userId'] as String,
        decoded['username'] as String,
      );
    } else if (type == 'error') {
      _handleError(decoded);
    } else if (type == 'user_banned') {
      final until = DateTime.parse(decoded['until'] as String).toLocal();
      state = state.copyWith(error: 'Вы забанены до ${_fmt(until)}');
    } else if (type == 'user_unbanned') {
      state = state.copyWith(clearError: true);
    } else if (type == 'account_deleted') {
      state = state.copyWith(error: 'Ваш аккаунт удалён');
    }
  }

  void _handleError(Map<String, dynamic> decoded) {
    final code = decoded['code'] as String?;
    final message = (decoded['message'] as String?) ?? 'Ошибка';
    if (code == 'banned') {
      final untilRaw = decoded['until'] as String?;
      final until =
          untilRaw != null ? DateTime.parse(untilRaw).toLocal() : null;
      state = state.copyWith(
        error: 'Вы забанены${until != null ? ' до ${_fmt(until)}' : ''}',
      );
    } else {
      state = state.copyWith(error: message);
    }
  }

  void _onTyping(String channelId, String userId, String username) {
    if (userId == this.userId) return; // не показываем себя
    final map = Map<String, List<TypingUser>>.from(state.typingByChannel);
    final List<TypingUser> list = [
      ...(map[channelId] ?? const <TypingUser>[]),
    ]..removeWhere((t) => t.userId == userId);
    list.add(TypingUser(
        userId, username, DateTime.now().add(const Duration(seconds: 5))));
    map[channelId] = list;
    state = state.copyWith(typingByChannel: map);
  }

  void _maybeNotify(ChatMessage msg) {
    if (msg.senderId == userId) return;
    if (state.mutedChannels.contains(msg.channelId)) return;
    if (AppState.isForeground) return;
    final channelName = state.channels
        .firstWhere((c) => c.id == msg.channelId,
            orElse: () => Channel(id: msg.channelId, name: msg.channelId))
        .name;
    NotificationService.instance.showMessage(
      title: '$channelName · ${msg.senderName}',
      body: (msg.text != null && msg.text!.isNotEmpty)
          ? msg.text!
          : '📷 Фото',
      channelId: msg.channelId,
    );
  }

  void _appendMessage(ChatMessage message) {
    if (!mounted) return;
    if (!state.loadedChannels.contains(message.channelId)) return;
    final current = state.messagesByChannel[message.channelId] ?? [];
    if (current.any((m) => m.id == message.id)) return;
    final list = [...current, message]
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    state = state.copyWith(
      messagesByChannel: {
        ...state.messagesByChannel,
        message.channelId: list,
      },
    );
  }

  void _applyPin(ChatMessage pinned) {
    final current = state.messagesByChannel[pinned.channelId];
    if (current == null) return;
    final updated = current
        .map((m) => m.channelId == pinned.channelId
            ? m.copyWith(pinned: m.id == pinned.id)
            : m)
        .toList();
    state = state.copyWith(
      messagesByChannel: {
        ...state.messagesByChannel,
        pinned.channelId: updated,
      },
    );
  }

  void _applyUnpin(String id, String channelId) {
    final current = state.messagesByChannel[channelId];
    if (current == null) return;
    final updated =
        current.map((m) => m.id == id ? m.copyWith(pinned: false) : m).toList();
    state = state.copyWith(
      messagesByChannel: {...state.messagesByChannel, channelId: updated},
    );
  }

  void _onDisconnect() {
    if (_disposed) return;
    if (mounted) state = state.copyWith(connected: false);
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 3), _connect);
  }

  void setReplyTo(ChatMessage? msg) {
    state = msg == null
        ? state.copyWith(clearReply: true)
        : state.copyWith(replyTo: msg);
  }

  void sendTyping() {
    if (_channel == null) return;
    _channel!.sink.add(jsonEncode({
      'type': 'typing',
      'channelId': state.currentChannelId,
    }));
  }

  void sendText(String text) {
    final t = text.trim();
    if (t.isEmpty || _channel == null) return;
    _channel!.sink.add(jsonEncode({
      'type': 'message',
      'channelId': state.currentChannelId,
      'text': t,
      if (state.replyTo != null) 'replyToId': state.replyTo!.id,
    }));
    state = state.copyWith(clearReply: true);
  }

  Future<void> sendMessage({
    String? text,
    List<int>? imageBytes,
    String? imageName,
  }) async {
    if (_channel == null) return;
    final trimmed = (text ?? '').trim();
    if (trimmed.isEmpty && imageBytes == null) return;

    String? imageUrl;
    if (imageBytes != null) {
      try {
        final result = await api.uploadFile(
            '/upload', imageBytes, imageName ?? 'photo.jpg');
        imageUrl = result['url'] as String?;
      } catch (e) {
        if (mounted) {
          state = state.copyWith(error: 'Ошибка загрузки: $e');
        }
        return;
      }
    }

    _channel!.sink.add(jsonEncode({
      'type': 'message',
      'channelId': state.currentChannelId,
      if (trimmed.isNotEmpty) 'text': trimmed,
      if (imageUrl != null) 'imageUrl': imageUrl,
      if (state.replyTo != null) 'replyToId': state.replyTo!.id,
    }));
    state = state.copyWith(clearReply: true);
  }

  void forwardMessage(ChatMessage msg, String targetChannelId) {
    if (_channel == null) return;
    _channel!.sink.add(jsonEncode({
      'type': 'message',
      'channelId': targetChannelId,
      if (msg.text != null) 'text': msg.text,
      if (msg.imageUrl != null) 'imageUrl': msg.imageUrl,
      'forwardedFrom': msg.senderName,
    }));
  }

  void pinMessage(ChatMessage msg) {
    if (_channel == null) return;
    if (msg.pinned) {
      _channel!.sink.add(jsonEncode({'type': 'unpin', 'messageId': msg.id}));
    } else {
      _channel!.sink.add(jsonEncode({'type': 'pin', 'messageId': msg.id}));
    }
  }

  void unpin(String messageId) {
    if (_channel == null) return;
    _channel!.sink.add(jsonEncode({'type': 'unpin', 'messageId': messageId}));
  }

  @override
  void dispose() {
    _disposed = true;
    _reconnectTimer?.cancel();
    _typingCleanup?.cancel();
    _sub?.cancel();
    _channel?.sink.close();
    super.dispose();
  }

  String _fmt(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.'
      '${d.month.toString().padLeft(2, '0')} '
      '${d.hour.toString().padLeft(2, '0')}:'
      '${d.minute.toString().padLeft(2, '0')}';
}