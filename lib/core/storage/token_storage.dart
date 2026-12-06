import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TokenStorage {
  static const _key = 'guild_token';
  static const _userKey = 'guild_user';
  static const _secure = FlutterSecureStorage();

  Future<void> save(String token, Map<String, dynamic> user) async {
    final userJson = jsonEncode(user);
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, token);
      await prefs.setString(_userKey, userJson);
    } else {
      await _secure.write(key: _key, value: token);
      await _secure.write(key: _userKey, value: userJson);
    }
  }

  Future<String?> readToken() async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_key);
    }
    return _secure.read(key: _key);
  }

  Future<Map<String, dynamic>?> readUser() async {
    String? raw;
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      raw = prefs.getString(_userKey);
    } else {
      raw = await _secure.read(key: _userKey);
    }
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<void> clear() async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);
      await prefs.remove(_userKey);
    } else {
      await _secure.delete(key: _key);
      await _secure.delete(key: _userKey);
    }
  }
}