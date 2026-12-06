import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/config.dart';
import '../../core/network/api_client.dart';
import '../../core/server/server_notifier.dart';
import '../../core/storage/token_storage.dart';
import '../../core/push/push_service.dart';
import 'auth_state.dart';
import 'models/user.dart';

final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient(() {
    final url = ref.read(serverProvider).activeUrl;
    return url ?? AppConfig.defaultBaseUrl;
  });
});

final tokenStorageProvider = Provider<TokenStorage>((_) => TokenStorage());

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(
    ref.read(apiClientProvider),
    ref.read(tokenStorageProvider),
  );
});

class AuthNotifier extends StateNotifier<AuthState> {
  final ApiClient _api;
  final TokenStorage _storage;

  AuthNotifier(this._api, this._storage)
      : super(const AuthState(loading: true)) {
    _restore();
  }

  Future<void> _restore() async {
    final token = await _storage.readToken();
    final userJson = await _storage.readUser();
    if (token == null || userJson == null) {
      state = const AuthState();
      return;
    }
    _api.setToken(token);
    state = AuthState(user: User.fromJson(userJson), token: token);

    // Свежий запрос /me — подхватить бан/удаление/роль
    try {
      final me = await _api.getJson('/me');
      final fresh = User.fromJson(me);
      await _storage.save(token, fresh.toJson());
      state = AuthState(user: fresh, token: token);
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await logout();
      }
    } catch (_) {
      // сеть упала — работаем на кэше
    }
  }

  Future<void> refreshMe() async {
    if (state.token == null) return;
    try {
      final me = await _api.getJson('/me');
      final fresh = User.fromJson(me);
      await _storage.save(state.token!, fresh.toJson());
      state = state.copyWith(user: fresh);
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await logout();
      }
    }
  }

  Future<bool> login(String username, String password) async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      final data = await _api.postJson('/auth/login', {
        'username': username,
        'password': password,
      });
      await _applyAuth(data);
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(loading: false, error: e.message);
      return false;
    }
  }

  Future<bool> register(
    String username,
    String password,
    String secret,
  ) async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      final data = await _api.postJson('/auth/register', {
        'username': username,
        'password': password,
        'secret': secret,
      });
      await _applyAuth(data);
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(loading: false, error: e.message);
      return false;
    }
  }

  Future<void> _applyAuth(Map<String, dynamic> data) async {
    final token = data['token'] as String;
    final user = User.fromJson(data['user'] as Map<String, dynamic>);
    _api.setToken(token);
    await _storage.save(token, user.toJson());
    state = AuthState(user: user, token: token);
  }

  Future<void> logout() async {
    try {
      await PushService.unregister();
    } catch (_) {}
    await _storage.clear();
    _api.setToken(null);
    state = const AuthState();
  }

  void updateUser(User user) {
    state = state.copyWith(user: user);
    if (state.token != null) {
      _storage.save(state.token!, user.toJson());
    }
  }
}