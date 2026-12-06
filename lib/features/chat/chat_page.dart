import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/server/server_notifier.dart';
import '../../core/theme/app_theme.dart';
import '../../core/util/download.dart';
import '../auth/auth_notifier.dart';
import '../shell/app_drawer.dart';
import 'chat_notifier.dart';
import 'models/channel.dart';
import 'models/message.dart';
import 'widgets/composer.dart';
import 'widgets/message_bubble.dart';

class ChatPage extends ConsumerStatefulWidget {
  const ChatPage({super.key});
  @override
  ConsumerState<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends ConsumerState<ChatPage>
    with WidgetsBindingObserver {
  final _scroll = ScrollController();
  final Map<String, GlobalKey> _messageKeys = {};
  String? _currentChannel;

  GlobalKey _keyFor(String id) =>
      _messageKeys.putIfAbsent(id, () => GlobalKey());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AppState.isForeground = true;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    AppState.isForeground = state == AppLifecycleState.resumed;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _scrollToBottom() async {
    await Future.delayed(const Duration(milliseconds: 50));
    if (_scroll.hasClients) {
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    }
  }

  void _scrollToMessage(String id) {
    final chat = ref.read(chatProvider);
    final idx = chat.messages.indexWhere((m) => m.id == id);
    if (idx < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Сообщение не найдено')),
      );
      return;
    }
    final key = _messageKeys[id];
    if (key?.currentContext != null) {
      Scrollable.ensureVisible(
        key!.currentContext!,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else if (_scroll.hasClients) {
      final fraction = idx / (chat.messages.length - 1).clamp(1, 999999);
      _scroll.animateTo(
        _scroll.position.maxScrollExtent * fraction,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  Future<void> _showMessageMenu(ChatMessage msg) async {
    final chat = ref.read(chatProvider.notifier);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.surfaceHigh,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.reply),
              title: const Text('Ответить'),
              onTap: () {
                Navigator.pop(ctx);
                chat.setReplyTo(msg);
              },
            ),
            if (msg.text != null && msg.text!.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.copy),
                title: const Text('Копировать текст'),
                onTap: () {
                  Clipboard.setData(ClipboardData(text: msg.text!));
                  Navigator.pop(ctx);
                },
              ),
            ListTile(
              leading: const Icon(Icons.forward),
              title: const Text('Переслать'),
              onTap: () {
                Navigator.pop(ctx);
                _showForwardPicker(msg);
              },
            ),
            ListTile(
              leading: Icon(
                  msg.pinned ? Icons.push_pin : Icons.push_pin_outlined),
              title: Text(msg.pinned ? 'Открепить' : 'Закрепить'),
              onTap: () {
                Navigator.pop(ctx);
                chat.pinMessage(msg);
              },
            ),
            if (msg.imageUrl != null)
              ListTile(
                leading: const Icon(Icons.download),
                title: const Text('Скачать фото'),
                onTap: () {
                  Navigator.pop(ctx);
                  openDownload(
                    context,
                    '${ref.read(activeUrlProvider)}${msg.imageUrl}?download=1',
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _showForwardPicker(ChatMessage msg) async {
    final chat = ref.read(chatProvider);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text('Переслать в...'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: chat.channels
              .where((c) => c.id != chat.currentChannelId)
              .map(
                (c) => ListTile(
                  title: Text(c.name),
                  onTap: () {
                    Navigator.pop(ctx);
                    ref
                        .read(chatProvider.notifier)
                        .forwardMessage(msg, c.id);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Переслано в «${c.name}»')),
                    );
                  },
                ),
              )
              .toList(),
        ),
      ),
    );
  }

  Future<void> _showChannelMenu(Channel channel) async {
    final chat = ref.read(chatProvider.notifier);
    final isAdmin = ref.read(authProvider).user?.isAdmin ?? false;
    final muted = ref.read(chatProvider).mutedChannels.contains(channel.id);

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.surfaceHigh,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(muted ? Icons.notifications : Icons.notifications_off),
              title: Text(muted ? 'Включить уведомления' : 'Отключить уведомления'),
              onTap: () async {
                Navigator.pop(ctx);
                await chat.toggleMute(channel.id);
              },
            ),
            if (isAdmin)
              ListTile(
                leading: const Icon(Icons.settings),
                title: const Text('Настройки канала'),
                onTap: () {
                  Navigator.pop(ctx);
                  _showChannelSettings(channel);
                },
              ),
            if (isAdmin && !channel.isDefault)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.redAccent),
                title: const Text('Удалить канал',
                    style: TextStyle(color: Colors.redAccent)),
                onTap: () async {
                  Navigator.pop(ctx);
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (c) => AlertDialog(
                      backgroundColor: AppTheme.surface,
                      title: const Text('Удалить канал?'),
                      content: Text('«${channel.name}» будет удалён. '
                          'Сообщения останутся в БД, но канал пропадёт из списка.'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(c, false),
                          child: const Text('Отмена'),
                        ),
                        ElevatedButton(
                          onPressed: () => Navigator.pop(c, true),
                          style:
                              ElevatedButton.styleFrom(backgroundColor: Colors.red),
                          child: const Text('Удалить'),
                        ),
                      ],
                    ),
                  );
                  if (ok == true) await chat.deleteChannel(channel.id);
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _showChannelSettings(Channel channel) async {
    final nameCtrl = TextEditingController(text: channel.name);
    bool adminOnly = channel.adminOnly;
    bool adminOnlyWrite = channel.adminOnlyWrite;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: AppTheme.surface,
          title: const Text('Настройки канала'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Название'),
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Только для админов'),
                  subtitle: const Text(
                    'Канал виден и доступен только админам',
                    style: TextStyle(fontSize: 11),
                  ),
                  value: adminOnly,
                  onChanged: (v) => setLocal(() => adminOnly = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Писать могут только админы'),
                  subtitle: const Text(
                    'Остальные видят канал, но не могут отправлять сообщения',
                    style: TextStyle(fontSize: 11),
                  ),
                  value: adminOnlyWrite,
                  onChanged: (v) => setLocal(() => adminOnlyWrite = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Отмена'),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(ctx);
                await ref.read(chatProvider.notifier).updateChannel(
                      channel.id,
                      name: nameCtrl.text.trim() != channel.name
                          ? nameCtrl.text.trim()
                          : null,
                      adminOnly: adminOnly != channel.adminOnly
                          ? adminOnly
                          : null,
                      adminOnlyWrite: adminOnlyWrite != channel.adminOnlyWrite
                          ? adminOnlyWrite
                          : null,
                    );
              },
              child: const Text('Сохранить'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showCreateChannel() async {
    final nameCtrl = TextEditingController();
    bool adminOnly = false;
    bool adminOnlyWrite = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: AppTheme.surface,
          title: const Text('Новый канал'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Название'),
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Только для админов'),
                value: adminOnly,
                onChanged: (v) => setLocal(() => adminOnly = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Писать могут только админы'),
                value: adminOnlyWrite,
                onChanged: (v) => setLocal(() => adminOnlyWrite = v),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Отмена'),
            ),
            ElevatedButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                Navigator.pop(ctx);
                await ref.read(chatProvider.notifier).createChannel(
                      name: name,
                      adminOnly: adminOnly,
                      adminOnlyWrite: adminOnlyWrite,
                    );
              },
              child: const Text('Создать'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final chat = ref.watch(chatProvider);
    final auth = ref.watch(authProvider);
    final myId = auth.user?.id;
    final baseUrl = ref.watch(activeUrlProvider);
    final isAdmin = auth.user?.isAdmin ?? false;

    if (_currentChannel != chat.currentChannelId) {
      _currentChannel = chat.currentChannelId;
      _messageKeys.clear();
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
    }

    ref.listen(chatProvider.select((s) => s.currentChannelId), (_, __) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
    });

    final typing = chat.typingInCurrent();

    return Scaffold(
      drawer: const AppDrawer(),
      appBar: AppBar(
        title: Row(
          children: [
            const CircleAvatar(
              radius: 16,
              backgroundColor: AppTheme.primary,
              child: Icon(Icons.shield, size: 18, color: Colors.white),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(chat.currentChannel?.name ?? 'Гильдия',
                        style: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w600)),
                    if (chat.currentChannel?.adminOnlyWrite == true) ...[
                      const SizedBox(width: 6),
                      const Icon(Icons.lock_outline,
                          size: 14, color: AppTheme.textSecondary),
                    ],
                    if (chat.isCurrentMuted) ...[
                      const SizedBox(width: 6),
                      const Icon(Icons.notifications_off,
                          size: 14, color: AppTheme.textSecondary),
                    ],
                  ],
                ),
                Text(
                  typing.isEmpty
                      ? '${chat.onlineCount} онлайн'
                      : _typingText(typing),
                  style: const TextStyle(
                      fontSize: 12, color: AppTheme.textSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Center(
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color:
                      chat.connected ? Colors.greenAccent : Colors.redAccent,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(authProvider.notifier).logout(),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: SizedBox(
            height: 48,
            child: Row(
              children: [
                Expanded(
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    itemCount: chat.channels.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, i) {
                      final c = chat.channels[i];
                      final selected = c.id == chat.currentChannelId;
                      final muted = chat.mutedChannels.contains(c.id);
                      return GestureDetector(
                        onLongPress: () => _showChannelMenu(c),
                        child: ChoiceChip(
                          label: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (c.adminOnly) ...[
                                Icon(Icons.shield,
                                    size: 12,
                                    color: selected
                                        ? Colors.white
                                        : AppTheme.primary),
                                const SizedBox(width: 4),
                              ],
                              Text(c.name),
                              if (c.adminOnlyWrite) ...[
                                const SizedBox(width: 4),
                                Icon(Icons.lock_outline,
                                    size: 12,
                                    color: selected
                                        ? Colors.white70
                                        : AppTheme.textSecondary),
                              ],
                              if (muted) ...[
                                const SizedBox(width: 4),
                                const Icon(Icons.notifications_off, size: 12),
                              ],
                            ],
                          ),
                          selected: selected,
                          onSelected: (_) =>
                              ref.read(chatProvider.notifier).switchChannel(c.id),
                          labelStyle: TextStyle(
                            color: selected ? Colors.white : AppTheme.textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                          backgroundColor: AppTheme.surfaceHigh,
                          selectedColor: AppTheme.primary,
                          showCheckmark: false,
                          side: BorderSide.none,
                        ),
                      );
                    },
                  ),
                ),
                if (isAdmin)
                  IconButton(
                    icon: const Icon(Icons.add),
                    tooltip: 'Создать канал',
                    onPressed: _showCreateChannel,
                  ),
              ],
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          if (auth.user?.isBanned == true)
            _buildBannedBanner(auth.user!),
          if (chat.pinnedMessage != null)
            _PinnedBar(
              message: chat.pinnedMessage!,
              onTap: () => _scrollToMessage(chat.pinnedMessage!.id),
              onUnpin: () =>
                  ref.read(chatProvider.notifier).unpin(chat.pinnedMessage!.id),
            ),
          Expanded(
            child: chat.loading && chat.messages.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : chat.messages.isEmpty
                    ? const Center(
                        child: Text('Пока нет сообщений',
                            style:
                                TextStyle(color: AppTheme.textSecondary)),
                      )
                    : ListView.builder(
                        controller: _scroll,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        itemCount: chat.messages.length,
                        itemBuilder: (context, i) {
                          final msg = chat.messages[i];
                          final prev = i > 0 ? chat.messages[i - 1] : null;
                          final showDate = prev == null ||
                              !_isSameDay(prev.timestamp, msg.timestamp);
                          final isOwn = msg.senderId == myId;
                          return Column(
                            key: _keyFor(msg.id),
                            children: [
                              if (showDate) _dateDivider(msg.timestamp),
                              MessageBubble(
                                message: msg,
                                isOwn: isOwn,
                                baseUrl: baseUrl,
                                onReplyTap: msg.replyTo != null
                                    ? () => _scrollToMessage(msg.replyTo!.id)
                                    : null,
                                onLongPress: _showMessageMenu,
                              ),
                            ],
                          );
                        },
                      ),
          ),
          if (auth.user?.isBanned != true && chat.canWriteInCurrent)
            const Composer()
          else
            const SizedBox(height: 8),
        ],
      ),
    );
  }

  String _typingText(List<TypingUser> users) {
    if (users.isEmpty) return '';
    final names = users.map((u) => u.username).toList();
    if (users.length == 1) return '${names[0]} печатает…';
    if (users.length == 2) return '${names[0]} и ${names[1]} печатают…';
    return '${names[0]}, ${names[1]} и ещё ${users.length - 2} печатают…';
  }

  Widget _buildBannedBanner(dynamic user) {
    final until = user.banEnd!;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      color: Colors.red.shade900.withOpacity(0.6),
      child: Row(
        children: [
          const Icon(Icons.block, color: Colors.white70, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Вы забанены до ${DateFormat('dd.MM HH:mm').format(until)}. '
              'Отправка сообщений недоступна.',
              style: const TextStyle(color: Colors.white, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Widget _dateDivider(DateTime date) {
    final now = DateTime.now();
    String label;
    if (_isSameDay(date, now)) {
      label = 'Сегодня';
    } else if (_isSameDay(date, now.subtract(const Duration(days: 1)))) {
      label = 'Вчера';
    } else {
      label = DateFormat('d MMMM yyyy', 'ru').format(date);
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: AppTheme.surfaceHigh,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(label,
            style: const TextStyle(
                fontSize: 12, color: AppTheme.textSecondary)),
      ),
    );
  }
}

class _PinnedBar extends StatelessWidget {
  final ChatMessage message;
  final VoidCallback onTap;
  final VoidCallback onUnpin;
  const _PinnedBar(
      {required this.message, required this.onTap, required this.onUnpin});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.surfaceHigh,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              const Icon(Icons.push_pin, color: AppTheme.primary, size: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Закреплённое сообщение',
                        style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.primary,
                            fontWeight: FontWeight.w600)),
                    Text(
                      (message.text != null && message.text!.isNotEmpty)
                          ? message.text!
                          : '📷 Фото',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 13, color: AppTheme.textPrimary),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 18),
                color: AppTheme.textSecondary,
                onPressed: onUnpin,
              ),
            ],
          ),
        ),
      ),
    );
  }
}