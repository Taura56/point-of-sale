import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../config/api_config.dart';
import '../../services/token_service.dart';

class MtushApiException implements Exception {
  const MtushApiException({required this.statusCode, required this.message});

  final int statusCode;
  final String message;

  @override
  String toString() => 'Exception: $message';
}

class MtushService {
  static Future<dynamic> get(String endpoint, {String? token}) async {
    final authToken = token ?? await TokenService.getToken();
    final response = await http.get(
      Uri.parse('${ApiConfig.baseUrl}$endpoint'),
      headers: {
        'Content-Type': 'application/json',
        if (authToken != null) 'Authorization': 'Bearer $authToken',
      },
    );
    return _handleResponse(response);
  }

  static Future<dynamic> post(
    String endpoint,
    Map<String, dynamic> data, {
    String? token,
  }) async {
    final authToken = token ?? await TokenService.getToken();
    final response = await http.post(
      Uri.parse('${ApiConfig.baseUrl}$endpoint'),
      headers: {
        'Content-Type': 'application/json',
        if (authToken != null) 'Authorization': 'Bearer $authToken',
      },
      body: jsonEncode(data),
    );
    return _handleResponse(response);
  }

  static Future<dynamic> patch(
    String endpoint,
    Map<String, dynamic> data, {
    String? token,
  }) async {
    final authToken = token ?? await TokenService.getToken();
    final response = await http.patch(
      Uri.parse('${ApiConfig.baseUrl}$endpoint'),
      headers: {
        'Content-Type': 'application/json',
        if (authToken != null) 'Authorization': 'Bearer $authToken',
      },
      body: jsonEncode(data),
    );
    return _handleResponse(response);
  }

  static Future<dynamic> delete(String endpoint, {String? token}) async {
    final authToken = token ?? await TokenService.getToken();
    final response = await http.delete(
      Uri.parse('${ApiConfig.baseUrl}$endpoint'),
      headers: {
        'Content-Type': 'application/json',
        if (authToken != null) 'Authorization': 'Bearer $authToken',
      },
    );
    return _handleResponse(response);
  }

  static dynamic _handleResponse(http.Response response) {
    final data = jsonDecode(response.body);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data;
    }

    final message = data is Map ? data['message']?.toString() : null;
    throw MtushApiException(
      statusCode: response.statusCode,
      message: message ?? 'Request failed',
    );
  }

  // Mtush-specific endpoint helpers

  static Future<dynamic> getInstallmentOrders({
    required String businessId,
    String? status,
  }) async {
    final query = status != null ? '?status=$status' : '';
    return get('/businesses/$businessId/mtush/installment-orders$query');
  }

  static Future<dynamic> createInstallmentOrder({
    required String businessId,
    required Map<String, dynamic> data,
  }) async {
    return post('/businesses/$businessId/mtush/installment-orders', data);
  }

  static Future<dynamic> addInstallmentPayment({
    required String businessId,
    required String orderId,
    required Map<String, dynamic> data,
  }) async {
    return post(
      '/businesses/$businessId/mtush/installment-orders/$orderId/payments',
      data,
    );
  }

  static Future<dynamic> collectInstallmentOrder({
    required String businessId,
    required String orderId,
  }) async {
    return post(
      '/businesses/$businessId/mtush/installment-orders/$orderId/collect',
      {},
    );
  }

  static Future<dynamic> cancelInstallmentOrder({
    required String businessId,
    required String orderId,
  }) async {
    return post(
      '/businesses/$businessId/mtush/installment-orders/$orderId/cancel',
      {},
    );
  }

  static Future<dynamic> getMtushDashboard({
    required String businessId,
    String? startDate,
    String? endDate,
  }) async {
    final queryParams = <String>[];
    if (startDate != null) queryParams.add('startDate=$startDate');
    if (endDate != null) queryParams.add('endDate=$endDate');
    final query = queryParams.isNotEmpty ? '?${queryParams.join('&')}' : '';
    return get('/businesses/$businessId/mtush/dashboard$query');
  }

  static Future<dynamic> getPurchases({required String businessId}) async {
    return get('/businesses/$businessId/mtush/purchases');
  }
}