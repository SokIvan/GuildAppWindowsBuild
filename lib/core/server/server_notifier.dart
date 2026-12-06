import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../config.dart';
import 'server_endpoint.dart';
import 'server_health.dart';
import 'server_state.dart';
import 'server_storage.dart';

final serverStorageProvider = Provider<ServerStorage>((_) => ServerStorage());
final serverHealthProvider = Provider<ServerHealth>((_) => ServerHealth());

final serverProvider = StateNotifierProvider<ServerNotifier, ServerState>((ref) {
  return ServerNotifier(
    ref.read(serverStorageProvider),
    ref.read(serverHealthProvider),
  );
});

/// Активный URL как отдельный Provider — чтобы зависимые провайдеры
/// (chat) реактивно пересоздавались при failover.
final activeUrlProvider = Provider<String>((ref) {
  return ref.watch(serverProvider.select((s) => s.activeUrl)) ??
      AppConfig.defaultBaseUrl;
});

class ServerNotifier extends StateNotifier<ServerState> {
  final ServerStorage _storage;
  final ServerHealth _health;
  Timer? _heartbeat;
  bool _disposed = false;

  ServerNotifier(this._storage, this._health) : super(const ServerState()) {
    _init();
  }

  Future<void> _init() async {
    state = state.copyWith(isChecking: true, clearError: true);

    final stored = await _storage.load();
    final initial = stored.isEmpty ? _defaultEndpoints() : stored;

    final working = await _findWorking(initial);

    if (working != null) {
      state = state.copyWith(
        initialized: true,
        endpoints: initial,
        activeUrl: working,
        isChecking: false,
      );
      await _storage.save(initial);
      _fetchAndMergeBackups();
      _startHeartbeat();
    } else {
      state = state.copyWith(
        initialized: true,
        endpoints: initial,
        clearActive: true,
        isChecking: false,
        error: 'Сервер не отвечает',
      );
      _startHeartbeat(); // продолжим пинговать — вдруг поднимется
    }
  }

  List<ServerEndpoint> _defaultEndpoints() {
    final list = <ServerEndpoint>[
      ServerEndpoint(
          url: AppConfig.defaultBaseUrl, type: ServerEndpointType.primary),
    ];
    final backup = AppConfig.defaultBackupUrl;
    if (backup != null) {
      list.add(
          ServerEndpoint(url: backup, type: ServerEndpointType.backup));
    }
    return list;
  }

  Future<String?> _findWorking(List<ServerEndpoint> endpoints) async {
    for (final ep in endpoints) {
      if (_disposed) return null;
      if (await _health.check(ep.url)) return ep.url;
    }
    return null;
  }

  Future<void> _fetchAndMergeBackups() async {
    if (state.activeUrl == null) return;
    final backups = await _health.fetchBackupUrls(state.activeUrl!);
    if (backups.isEmpty || _disposed) return;

    final existing = state.endpoints.map((e) => e.url).toSet();
    final additions = backups
        .where((u) => !existing.contains(u))
        .map((u) => ServerEndpoint(url: u, type: ServerEndpointType.backup))
        .toList();
    if (additions.isEmpty) return;

    final merged = [...state.endpoints, ...additions];
    state = state.copyWith(endpoints: merged);
    await _storage.save(merged);
  }

  /// Пользователь вводит URL вручную с экрана ошибки.
  /// Возвращает true, если по этому адресу сервер ожил.
  Future<bool> setCustomUrl(String raw) async {
    final url = _normalize(raw);
    if (url == null) {
      state = state.copyWith(
          error: 'URL должен начинаться с http:// или https://');
      return false;
    }

    state = state.copyWith(isChecking: true, clearError: true);
    final ok = await _health.check(url);
    if (!ok) {
      state = state.copyWith(
        isChecking: false,
        error: 'Сервер по адресу $url не отвечает',
      );
      return false;
    }

    // Успешно: custom всегда первый, заменяет прежний custom
    final filtered = state.endpoints
        .where((e) => e.type != ServerEndpointType.custom)
        .toList();
    final merged = [
      ServerEndpoint(url: url, type: ServerEndpointType.custom),
      ...filtered,
    ];

    state = state.copyWith(
      endpoints: merged,
      activeUrl: url,
      isChecking: false,
      clearError: true,
    );
    await _storage.save(merged);
    _fetchAndMergeBackups();
    _startHeartbeat();
    return true;
  }

  String? _normalize(String raw) {
    var u = raw.trim();
    if (u.isEmpty) return null;
    if (!u.startsWith('http://') && !u.startsWith('https://')) {
      u = 'http://$u';
    }
    while (u.endsWith('/')) {
      u = u.substring(0, u.length - 1);
    }
    return u;
  }

  /// Ручной повторный пинг (кнопка «Повторить» на экране ошибки).
  Future<void> retry() async {
    if (state.isChecking) return;
    state = state.copyWith(isChecking: true, clearError: true);
    final working = await _findWorking(state.endpoints);
    if (working != null) {
      state = state.copyWith(activeUrl: working, isChecking: false);
      _startHeartbeat();
    } else {
      state = state.copyWith(
        isChecking: false,
        clearActive: true,
        error: 'Ни один сервер не отвечает',
      );
    }
  }

  void _startHeartbeat() {
    _heartbeat?.cancel();
    _heartbeat = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _checkActive(),
    );
  }

  Future<void> _checkActive() async {
    if (_disposed) return;

    // Активный URL ещё жив — не дёргаем.
    if (state.activeUrl != null &&
        await _health.check(state.activeUrl!)) {
      return;
    }

    // Активный упал (или его не было) — ищем работающий.
    final working = await _findWorking(state.endpoints);
    if (working != null && working != state.activeUrl) {
      state = state.copyWith(activeUrl: working, clearError: true);
      return;
    }
    if (working == null && state.activeUrl != null) {
      state = state.copyWith(
        clearActive: true,
        error: 'Все серверы недоступны',
      );
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _heartbeat?.cancel();
    super.dispose();
  }
}