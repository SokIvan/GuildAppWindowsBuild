import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'server_endpoint.dart';

class ServerStorage {
  static const _keyEndpoints = 'server_endpoints';

  Future<List<ServerEndpoint>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyEndpoints);
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .whereType<Map<String, dynamic>>()
          .map(ServerEndpoint.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> save(List<ServerEndpoint> endpoints) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keyEndpoints,
      jsonEncode(endpoints.map((e) => e.toJson()).toList()),
    );
  }
}