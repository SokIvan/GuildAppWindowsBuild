import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'models/game_map.dart';
import 'models/map_display_settings.dart';

class PersonalMapStorage {
  String _key(String mapId) => 'personal_map_$mapId';
  static const _displayKey = 'map_display_settings';

  Future<GameMap?> load(String mapId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key(mapId));
    if (raw == null) return null;
    try {
      return GameMap.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> save(GameMap map) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key(map.id), jsonEncode(map.toJson()));
  }

  Future<void> delete(String mapId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key(mapId));
  }

  Future<MapDisplaySettings> loadDisplay() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_displayKey);
    if (raw == null) return const MapDisplaySettings();
    try {
      return MapDisplaySettings.fromJson(
          jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const MapDisplaySettings();
    }
  }

  Future<void> saveDisplay(MapDisplaySettings s) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_displayKey, jsonEncode(s.toJson()));
  }
}