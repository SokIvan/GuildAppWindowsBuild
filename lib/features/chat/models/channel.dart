class Channel {
  final String id;
  final String name;
  final bool adminOnly;
  final bool adminOnlyWrite;
  final bool isDefault;

  Channel({
    required this.id,
    required this.name,
    this.adminOnly = false,
    this.adminOnlyWrite = false,
    this.isDefault = false,
  });

  factory Channel.fromJson(Map<String, dynamic> j) => Channel(
        id: j['id'] as String,
        name: j['name'] as String,
        adminOnly: (j['adminOnly'] as bool?) ?? false,
        adminOnlyWrite: (j['adminOnlyWrite'] as bool?) ?? false,
        isDefault: (j['isDefault'] as bool?) ?? false,
      );
}