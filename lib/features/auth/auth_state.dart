import 'models/user.dart';

class AuthState {
  final User? user;
  final String? token;
  final bool loading;
  final String? error;

  const AuthState({
    this.user,
    this.token,
    this.loading = false,
    this.error,
  });

  bool get isAuthenticated => user != null && token != null;

  AuthState copyWith({
    User? user,
    String? token,
    bool? loading,
    String? error,
    bool clearError = false,
  }) {
    return AuthState(
      user: user ?? this.user,
      token: token ?? this.token,
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}