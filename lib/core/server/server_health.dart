import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

class ServerHealth {
  final http.Client _client = http.Client();

  Future<bool> check(String url, {Duration timeout = const Duration(seconds: 3)}) async {
    try {
      final resp = await _client
          .get(Uri.parse(url), headers: {'Accept': 'application/json'})
          .timeout(timeout);
      if (resp.statusCode != 200) return false;
      final decoded = jsonDecode(resp.body);
      return decoded is Map && decoded['status'] == 'ok';
    } catch (_) {
      return false;
    }
  }

  Future<List<String>> fetchBackupUrls(String baseUrl,
      {Duration timeout = const Duration(seconds: 3)}) async {
    try {
      final resp = await _client
          .get(Uri.parse('$baseUrl/config'), headers: {'Accept': 'application/json'})
          .timeout(timeout);
      if (resp.statusCode != 200) return [];
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final list = (data['backup_urls'] as List?)?.whereType<String>() ?? [];
      return list.toList();
    } catch (_) {
      return [];
    }
  }
}