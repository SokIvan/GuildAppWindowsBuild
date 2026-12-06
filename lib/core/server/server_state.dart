import 'server_endpoint.dart';

class ServerState {
  final bool initialized;
  final List<ServerEndpoint> endpoints;
  final String? activeUrl;
  final bool isChecking;
  final String? error;

  const ServerState({
    this.initialized = false,
    this.endpoints = const [],
    this.activeUrl,
    this.isChecking = false,
    this.error,
  });

  ServerState copyWith({
    bool? initialized,
    List<ServerEndpoint>? endpoints,
    String? activeUrl,
    bool clearActive = false,
    bool? isChecking,
    String? error,
    bool clearError = false,
  }) =>
      ServerState(
        initialized: initialized ?? this.initialized,
        endpoints: endpoints ?? this.endpoints,
        activeUrl: clearActive ? null : (activeUrl ?? this.activeUrl),
        isChecking: isChecking ?? this.isChecking,
        error: clearError ? null : (error ?? this.error),
      );
}