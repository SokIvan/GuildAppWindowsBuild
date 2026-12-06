enum ServerEndpointType { primary, backup, custom }

class ServerEndpoint {
  final String url;
  final ServerEndpointType type;

  const ServerEndpoint({required this.url, required this.type});

  Map<String, dynamic> toJson() => {'url': url, 'type': type.name};

  factory ServerEndpoint.fromJson(Map<String, dynamic> j) => ServerEndpoint(
        url: j['url'] as String,
        type: ServerEndpointType.values.firstWhere(
          (t) => t.name == j['type'],
          orElse: () => ServerEndpointType.backup,
        ),
      );

  ServerEndpoint copyWith({String? url, ServerEndpointType? type}) =>
      ServerEndpoint(url: url ?? this.url, type: type ?? this.type);
}