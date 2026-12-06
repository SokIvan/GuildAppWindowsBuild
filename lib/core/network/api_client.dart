import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  ApiException(this.message, {this.statusCode});
  @override
  String toString() => message;
}

class ApiClient {
  final http.Client _client = http.Client();
  final String Function() _baseUrlProvider;
  String? _token;

  ApiClient(this._baseUrlProvider);

  String get baseUrl => _baseUrlProvider();

  void setToken(String? token) => _token = token;
  String? get token => _token;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

  Future<Map<String, dynamic>> postJson(
    String path,
    Map<String, dynamic> body,
  ) async {
    final resp = await _client.post(
      Uri.parse('$baseUrl$path'),
      headers: _headers,
      body: jsonEncode(body),
    );
    return _decode(resp);
  }

  Future<Map<String, dynamic>> putJson(
    String path,
    Map<String, dynamic> body,
  ) async {
    final resp = await _client.put(
      Uri.parse('$baseUrl$path'),
      headers: _headers,
      body: jsonEncode(body),
    );
    return _decode(resp);
  }

  Future<Map<String, dynamic>> deleteJson(String path) async {
    final resp = await _client.delete(
      Uri.parse('$baseUrl$path'),
      headers: _headers,
    );
    return _decode(resp);
  }

  Future<List<dynamic>> getList(String path) async {
    final resp = await _client.get(
      Uri.parse('$baseUrl$path'),
      headers: _headers,
    );
    final decoded = resp.body.isEmpty ? null : jsonDecode(resp.body);
    if (resp.statusCode >= 400) {
      final msg = decoded is Map && decoded['error'] != null
          ? decoded['error'].toString()
          : 'HTTP ${resp.statusCode}';
      throw ApiException(msg, statusCode: resp.statusCode);
    }
    return (decoded as List<dynamic>?) ?? [];
  }

  Future<Map<String, dynamic>> getJson(String path) async {
    final resp = await _client.get(
      Uri.parse('$baseUrl$path'),
      headers: _headers,
    );
    final decoded = resp.body.isEmpty ? null : jsonDecode(resp.body);
    if (resp.statusCode >= 400) {
      final msg = decoded is Map && decoded['error'] != null
          ? decoded['error'].toString()
          : 'HTTP ${resp.statusCode}';
      throw ApiException(msg, statusCode: resp.statusCode);
    }
    return decoded is Map<String, dynamic> ? decoded : {};
  }

  Future<Map<String, dynamic>> uploadFile(
    String path,
    List<int> bytes,
    String filename,
  ) async {
    final req = http.MultipartRequest('POST', Uri.parse('$baseUrl$path'));
    if (_token != null) req.headers['Authorization'] = 'Bearer $_token';
    req.files
        .add(http.MultipartFile.fromBytes('file', bytes, filename: filename));
    final streamed = await _client.send(req);
    final resp = await http.Response.fromStream(streamed);
    return _decode(resp);
  }

  Map<String, dynamic> _decode(http.Response resp) {
    final body = resp.body.isEmpty ? null : jsonDecode(resp.body);
    if (resp.statusCode >= 400) {
      final msg = body is Map && body['error'] != null
          ? body['error'].toString()
          : 'HTTP ${resp.statusCode}';
      throw ApiException(msg, statusCode: resp.statusCode);
    }
    return body is Map<String, dynamic> ? body : {};
  }
}