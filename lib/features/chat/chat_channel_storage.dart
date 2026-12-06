import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class ChatChannelStorage {
  static const _muteKey = 'muted_channels';

  Future<Set<String>> loadMuted() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_muteKey);
    if (raw == null) return {};
    try {
      return (jsonDecode(raw) as List).cast<String>().toSet();
    } catch (_) {
      return {};
    }
  }

  Future<void> saveMuted(Set<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_muteKey, jsonEncode(ids.toList()));
  }
}