class User {
  final String id;
  final String username;
  final String role;
  final DateTime? banEnd;

  User({
    required this.id,
    required this.username,
    this.role = 'member',
    this.banEnd,
  });

  bool get isAdmin => role == 'admin';

  bool get isBanned {
    if (banEnd == null) return false;
    return DateTime.now().isBefore(banEnd!);
  }

  factory User.fromJson(Map<String, dynamic> json) => User(
        id: json['id'] as String,
        username: json['username'] as String,
        role: (json['role'] as String?) ?? 'member',
        banEnd: json['banEnd'] != null
            ? DateTime.parse(json['banEnd'] as String).toLocal()
            : null,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'role': role,
        'banEnd': banEnd?.toUtc().toIso8601String(),
      };

  User copyWith({String? role, DateTime? banEnd, bool clearBan = false}) =>
      User(
        id: id,
        username: username,
        role: role ?? this.role,
        banEnd: clearBan ? null : (banEnd ?? this.banEnd),
      );
}