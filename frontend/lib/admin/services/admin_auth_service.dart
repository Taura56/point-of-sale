import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../config/api_config.dart';
import 'admin_token_service.dart';

class AdminAuthService {
  static Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };

  static Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final url = Uri.parse(
      '${ApiConfig.baseUrl}/admin/login',
    );

    final response = await http.post(
      url,
      headers: _headers,
      body: jsonEncode({
        'email': email.trim(),
        'password': password,
      }),
    );

    final data = _decodeResponse(response);

    if (data['success'] != true || data['token'] == null) {
      throw Exception(
        data['message']?.toString() ?? 'Admin login failed.',
      );
    }

    await AdminTokenService.saveToken(
      data['token'].toString(),
    );

    return Map<String, dynamic>.from(data['admin'] ?? {});
  }

  static Future<Map<String, dynamic>> getCurrentAdmin() async {
    final token = await AdminTokenService.getToken();

    if (token == null || token.isEmpty) {
      throw Exception('No admin session found. Please log in.');
    }

    final url = Uri.parse(
      '${ApiConfig.baseUrl}/admin/me',
    );

    final response = await http.get(
      url,
      headers: {
        ..._headers,
        'Authorization': 'Bearer $token',
      },
    );

    try {
      final data = _decodeResponse(response);

      if (data['success'] != true || data['admin'] == null) {
        throw Exception('Unable to validate admin session.');
      }

      return Map<String, dynamic>.from(data['admin']);
    } catch (_) {
      if (response.statusCode == 401) {
        await AdminTokenService.deleteToken();
      }
      rethrow;
    }
  }

  static Future<void> logout({String? token}) async {
    final storedToken = token ?? await AdminTokenService.getToken();
    try {
      if (storedToken == null || storedToken.isEmpty) return;

      final response = await http.post(
        Uri.parse('${ApiConfig.baseUrl}/admin/logout'),
        headers: {
          ..._headers,
          'Authorization': 'Bearer $storedToken',
        },
      );
      _decodeResponse(response);
    } finally {
      await AdminTokenService.deleteToken();
    }
  }

  static Map<String, dynamic> _decodeResponse(
    http.Response response,
  ) {
    dynamic decoded;

    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      throw Exception(
        'The server returned an invalid response (${response.statusCode}).',
      );
    }

    final data = decoded is Map
        ? Map<String, dynamic>.from(decoded)
        : <String, dynamic>{};

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        data['message']?.toString() ??
            'Request failed (${response.statusCode}).',
      );
    }

    return data;
  }
}
