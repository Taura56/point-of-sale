import 'package:flutter/foundation.dart';

import '../services/admin_api_service.dart';
import '../services/admin_auth_service.dart';
import '../services/admin_token_service.dart';
import '../models/admin_user.dart';
import '../models/admin_business.dart';
import '../models/admin_subscription.dart';
import '../models/admin_payment.dart';
import '../models/admin_kpi.dart';
import '../models/admin_audit_log.dart';

class AdminProvider extends ChangeNotifier {
  String? _token;
  bool _isAuthenticated = false;
  bool _isLoading = false;
  String? _error;
  Map<String, dynamic>? _adminInfo;

  AdminKPI? _kpis;
  List<dynamic> _recentActivity = [];
  List<dynamic> _recentRegistrations = [];
  List<dynamic> _recentBusinesses = [];
  Map<String, dynamic> _analytics = {};

  List<AdminUser> _users = [];
  int _userTotal = 0;

  List<AdminBusiness> _businesses = [];
  int _businessTotal = 0;

  List<AdminSubscription> _subscriptions = [];
  int _subscriptionTotal = 0;

  List<AdminPayment> _payments = [];
  int _paymentTotal = 0;

  List<AdminAuditLog> _auditLogs = [];
  int _auditTotal = 0;
  Map<String, dynamic> _monitoringHealth = {};
  Map<String, dynamic> _monitoringStats = {};

  Map<String, dynamic> _settings = {};
  List<dynamic> _modules = [];

  String? get token => _token;
  bool get isAuthenticated => _isAuthenticated;
  bool get isLoading => _isLoading;
  String? get error => _error;
  Map<String, dynamic>? get adminInfo => _adminInfo;

  AdminKPI? get kpis => _kpis;
  List<dynamic> get recentActivity => _recentActivity;
  List<dynamic> get recentRegistrations => _recentRegistrations;
  List<dynamic> get recentBusinesses => _recentBusinesses;
  Map<String, dynamic> get analytics => _analytics;

  List<AdminUser> get users => _users;
  int get userTotal => _userTotal;

  List<AdminBusiness> get businesses => _businesses;
  int get businessTotal => _businessTotal;

  List<AdminSubscription> get subscriptions => _subscriptions;
  int get subscriptionTotal => _subscriptionTotal;

  List<AdminPayment> get payments => _payments;
  int get paymentTotal => _paymentTotal;

  List<AdminAuditLog> get auditLogs => _auditLogs;
  int get auditTotal => _auditTotal;
  Map<String, dynamic> get monitoringHealth => _monitoringHealth;
  Map<String, dynamic> get monitoringStats => _monitoringStats;

  Map<String, dynamic> get settings => _settings;
  List<dynamic> get modules => _modules;

  Future<void> setToken(String token) async {
    _token = token;
    await AdminTokenService.saveToken(token);
    _isAuthenticated = true;
    _error = null;
    notifyListeners();
  }

  Future<bool> checkSession() async {
    try {
      final token = await AdminTokenService.getToken();

      if (token == null || token.isEmpty) {
        _token = null;
        _isAuthenticated = false;
        _adminInfo = null;
        notifyListeners();
        return false;
      }

      _token = token;

      // Validate the stored token against the backend.
      _adminInfo = await AdminAuthService.getCurrentAdmin();

      _isAuthenticated = true;
      _error = null;
      notifyListeners();

      return true;
    } catch (e) {
      _token = null;
      _isAuthenticated = false;
      _adminInfo = null;
      if (e is AdminApiException && e.statusCode == 401) {
        await AdminTokenService.deleteToken();
        _error = 'Your admin session has expired. Please sign in again.';
      } else {
        _error = e.toString();
      }
      notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    final token = _token;
    _token = null;
    _isAuthenticated = false;
    _adminInfo = null;
    _error = null;
    _kpis = null;
    _users = [];
    _businesses = [];
    _subscriptions = [];
    _payments = [];
    _auditLogs = [];
    _recentActivity = [];
    _recentRegistrations = [];
    _recentBusinesses = [];
    _analytics = {};
    _monitoringHealth = {};
    _monitoringStats = {};
    _settings = {};
    _modules = [];
    try {
      await AdminAuthService.logout(token: token);
    } finally {
      await AdminTokenService.deleteToken();
      notifyListeners();
    }
  }

  void setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  void setError(String? error) {
    _error = error;
    notifyListeners();
  }

  void _handleError(Object error) {
    _error = error.toString();
    if (error is AdminApiException && error.statusCode == 401) {
      _token = null;
      _isAuthenticated = false;
      _adminInfo = null;
      _error = 'Your admin session has expired. Please sign in again.';
    }
    notifyListeners();
  }

  Future<void> loadDashboard() async {
    if (_token == null) return;
    try {
      setLoading(true);
      final data = await AdminApiService.get('/admin/dashboard/overview', token: _token!);
      if (data['success'] == true) {
        final d = data['data'];
        _kpis = AdminKPI.fromJson(d['kpis']);
        _recentActivity = d['recentActivity'] ?? [];
        _recentRegistrations = d['recentRegistrations'] ?? [];
        _recentBusinesses = d['recentBusinesses'] ?? [];
        _analytics = Map<String, dynamic>.from(d['analytics'] ?? {});
        _error = null;
      }
    } catch (e) {
      _handleError(e);
    } finally {
      setLoading(false);
    }
  }

  Future<void> loadUsers({int page = 1, int limit = 20, String? search, String? status}) async {
    if (_token == null) return;
    try {
      setLoading(true);
      final queryParams = <String, String>{'page': page.toString(), 'limit': limit.toString()};
      if (search != null && search.isNotEmpty) queryParams['search'] = search;
      if (status != null && status.isNotEmpty) queryParams['status'] = status;
      final queryString = queryParams.entries.map((e) => '${e.key}=${Uri.encodeComponent(e.value)}').join('&');
      final data = await AdminApiService.get('/admin/users?$queryString', token: _token!);
      if (data['success'] == true) {
        final d = data['data'];
        _users = (d['users'] as List<dynamic>?)?.map((u) => AdminUser.fromJson(u)).toList() ?? [];
        _userTotal = d['pagination']?['total'] ?? 0;
      }
    } catch (e) {
      _handleError(e);
    } finally {
      setLoading(false);
    }
  }

  Future<void> loadBusinesses({int page = 1, int limit = 20, String? search, String? businessType, String? status}) async {
    if (_token == null) return;
    try {
      setLoading(true);
      final queryParams = <String, String>{'page': page.toString(), 'limit': limit.toString()};
      if (search != null && search.isNotEmpty) queryParams['search'] = search;
      if (businessType != null && businessType.isNotEmpty) queryParams['businessType'] = businessType;
      if (status != null && status.isNotEmpty) queryParams['status'] = status;
      final queryString = queryParams.entries.map((e) => '${e.key}=${Uri.encodeComponent(e.value)}').join('&');
      final data = await AdminApiService.get('/admin/businesses?$queryString', token: _token!);
      if (data['success'] == true) {
        final d = data['data'];
        _businesses = (d['businesses'] as List<dynamic>?)?.map((b) => AdminBusiness.fromJson(b)).toList() ?? [];
        _businessTotal = d['pagination']?['total'] ?? 0;
      }
    } catch (e) {
      _handleError(e);
    } finally {
      setLoading(false);
    }
  }

  Future<void> loadPayments({int page = 1, int limit = 20, String? status, String? search}) async {
    if (_token == null) return;
    try {
      setLoading(true);
      final queryParams = <String, String>{'page': page.toString(), 'limit': limit.toString()};
      if (status != null && status.isNotEmpty) queryParams['status'] = status;
      if (search != null && search.isNotEmpty) queryParams['search'] = search;
      final queryString = queryParams.entries.map((e) => '${e.key}=${Uri.encodeComponent(e.value)}').join('&');
      final data = await AdminApiService.get('/admin/payments?$queryString', token: _token!);
      if (data['success'] == true) {
        final d = data['data'];
        _payments = (d['payments'] as List<dynamic>?)?.map((p) => AdminPayment.fromJson(p)).toList() ?? [];
        _paymentTotal = d['pagination']?['total'] ?? 0;
      }
    } catch (e) {
      _handleError(e);
    } finally {
      setLoading(false);
    }
  }

  Future<void> loadAuditLogs({
    int page = 1,
    int limit = 20,
    String? action,
    String? entityType,
    String? search,
  }) async {
    if (_token == null) return;
    try {
      setLoading(true);
      final queryParams = <String, String>{'page': page.toString(), 'limit': limit.toString()};
      if (action != null && action.isNotEmpty) queryParams['action'] = action;
      if (entityType != null && entityType.isNotEmpty) queryParams['entityType'] = entityType;
      if (search != null && search.isNotEmpty) queryParams['search'] = search;
      final queryString = queryParams.entries.map((e) => '${e.key}=${Uri.encodeComponent(e.value)}').join('&');
      final data = await AdminApiService.get('/admin/audit-logs?$queryString', token: _token!);
      if (data['success'] == true) {
        final d = data['data'];
        _auditLogs = (d['logs'] as List<dynamic>?)?.map((l) => AdminAuditLog.fromJson(l)).toList() ?? [];
        _auditTotal = d['pagination']?['total'] ?? 0;
      }
    } catch (e) {
      _handleError(e);
    } finally {
      setLoading(false);
    }
  }

  Future<void> loadSettings() async {
    if (_token == null) return;
    try {
      final data = await AdminApiService.get('/admin/settings', token: _token!);
      if (data['success'] == true) {
        _settings = data['data'] ?? {};
      }
    } catch (e) {
      _handleError(e);
    }
  }

  Future<void> loadModules() async {
    if (_token == null) return;
    try {
      final data = await AdminApiService.get('/admin/modules', token: _token!);
      if (data['success'] == true) {
        _modules = data['data'] ?? [];
      }
    } catch (e) {
      _handleError(e);
    }
  }

  Future<void> loadMonitoring() async {
    if (_token == null) return;
    try {
      setLoading(true);
      final responses = await Future.wait([
        AdminApiService.get('/admin/monitoring/health', token: _token!),
        AdminApiService.get('/admin/monitoring/stats', token: _token!),
      ]);
      final healthResponse = responses[0] as Map<String, dynamic>;
      final statsResponse = responses[1] as Map<String, dynamic>;
      _monitoringHealth = Map<String, dynamic>.from(
        healthResponse['data'] as Map? ?? {},
      );
      _monitoringStats = Map<String, dynamic>.from(
        statsResponse['data'] as Map? ?? {},
      );
      _error = null;
    } catch (e) {
      _handleError(e);
    } finally {
      setLoading(false);
    }
  }

  Future<void> loadSubscriptions({int page = 1, int limit = 20, String? status}) async {
    if (_token == null) return;
    try {
      setLoading(true);
      final queryParams = <String, String>{'page': page.toString(), 'limit': limit.toString()};
      if (status != null && status.isNotEmpty) queryParams['status'] = status;
      final queryString = queryParams.entries.map((e) => '${e.key}=${Uri.encodeComponent(e.value)}').join('&');
      final data = await AdminApiService.get('/admin/subscriptions?$queryString', token: _token!);
      if (data['success'] == true) {
        final d = data['data'];
        _subscriptions = (d['subscriptions'] as List<dynamic>?)?.map((s) => AdminSubscription.fromJson(s)).toList() ?? [];
        _subscriptionTotal = d['pagination']?['total'] ?? 0;
      }
    } catch (e) {
      _handleError(e);
    } finally {
      setLoading(false);
    }
  }

  Future<Map<String, dynamic>> createUser(Map<String, dynamic> data) async {
    if (_token == null) throw Exception('Not authenticated');
    final response = await AdminApiService.post('/admin/users', data, token: _token!);
    return response;
  }

  Future<Map<String, dynamic>> updateUser(String userId, Map<String, dynamic> data) async {
    if (_token == null) throw Exception('Not authenticated');
    final response = await AdminApiService.patch('/admin/users/$userId', data, token: _token!);
    return response;
  }

  Future<Map<String, dynamic>> updateUserRole(
    String userId, {
    required String businessId,
    required String role,
    String? transferOwnerTo,
  }) async {
    if (_token == null) throw Exception('Not authenticated');
    final response = await AdminApiService.patch(
      '/admin/users/$userId/role',
      _userRoleUpdateBody(businessId, role, transferOwnerTo),
      token: _token!,
    );
    return response;
  }

  Map<String, dynamic> _userRoleUpdateBody(
    String businessId,
    String role,
    String? transferOwnerTo,
  ) {
    final body = <String, dynamic>{
      'businessId': businessId,
      'role': role,
    };
    if (transferOwnerTo != null) {
      body['transferOwnerTo'] = transferOwnerTo;
    }
    return body;
  }

  Future<Map<String, dynamic>> suspendUser(String userId, {String? reason}) async {
    if (_token == null) throw Exception('Not authenticated');
    final response = await AdminApiService.patch('/admin/users/$userId/suspend', {'reason': reason}, token: _token!);
    return response;
  }

  Future<Map<String, dynamic>> reactivateUser(String userId) async {
    if (_token == null) throw Exception('Not authenticated');
    final response = await AdminApiService.patch('/admin/users/$userId/reactivate', {}, token: _token!);
    return response;
  }

  Future<Map<String, dynamic>> resetUserPassword(String userId, String newPassword) async {
    if (_token == null) throw Exception('Not authenticated');
    final response = await AdminApiService.post('/admin/users/$userId/reset-password', {'newPassword': newPassword}, token: _token!);
    return response;
  }

  Future<Map<String, dynamic>> suspendBusiness(String businessId, {String? reason}) async {
    if (_token == null) throw Exception('Not authenticated');
    final response = await AdminApiService.patch('/admin/businesses/$businessId/suspend', {'reason': reason}, token: _token!);
    return response;
  }

  Future<Map<String, dynamic>> reactivateBusiness(String businessId) async {
    if (_token == null) throw Exception('Not authenticated');
    final response = await AdminApiService.patch('/admin/businesses/$businessId/reactivate', {}, token: _token!);
    return response;
  }

  Future<Map<String, dynamic>> updateSetting(String key, dynamic value) async {
    if (_token == null) throw Exception('Not authenticated');
    final response = await AdminApiService.patch('/admin/settings/$key', {'value': value}, token: _token!);
    return response;
  }

  Future<Map<String, dynamic>> toggleModule(String moduleKey, bool isAvailable) async {
    if (_token == null) throw Exception('Not authenticated');
    final response = await AdminApiService.patch('/admin/modules/$moduleKey/toggle', {'isAvailable': isAvailable}, token: _token!);
    return response;
  }

  // ---- User details ----
  Future<Map<String, dynamic>> getUserDetails(String userId) async {
    if (_token == null) throw Exception('Not authenticated');
    final response = await AdminApiService.get('/admin/users/$userId', token: _token!);
    return response;
  }

  // ---- Delete user (sends JSON body required by backend) ----
  Future<Map<String, dynamic>> deleteUser(String userId, {required bool confirm, String? transferBusinessTo}) async {
    if (_token == null) throw Exception('Not authenticated');
    final body = <String, dynamic>{'confirm': confirm};
    if (transferBusinessTo != null && transferBusinessTo.isNotEmpty) {
      body['transferBusinessTo'] = transferBusinessTo;
    }
    final response = await AdminApiService.deleteWithBody('/admin/users/$userId', body, token: _token!);
    return response;
  }

  // ---- Business details ----
  Future<Map<String, dynamic>> getBusinessDetails(String businessId) async {
    if (_token == null) throw Exception('Not authenticated');
    final response = await AdminApiService.get('/admin/businesses/$businessId', token: _token!);
    return response;
  }

  Future<Map<String, dynamic>> updateBusiness(
    String businessId,
    Map<String, dynamic> data,
  ) async {
    if (_token == null) throw Exception('Not authenticated');
    final response = await AdminApiService.patch(
      '/admin/businesses/$businessId',
      data,
      token: _token!,
    );
    return response;
  }

  Future<Map<String, dynamic>> deleteBusiness(
    String businessId, {
    required bool confirm,
  }) async {
    if (_token == null) throw Exception('Not authenticated');
    final response = await AdminApiService.deleteWithBody(
      '/admin/businesses/$businessId',
      {'confirm': confirm},
      token: _token!,
    );
    return response;
  }

  // ---- Subscription plans ----
  Future<Map<String, dynamic>> createPlan(Map<String, dynamic> data) async {
    if (_token == null) throw Exception('Not authenticated');
    final response = await AdminApiService.post('/admin/subscriptions/plans', data, token: _token!);
    return response;
  }

  // ---- Assign subscription ----
  Future<Map<String, dynamic>> assignSubscription(Map<String, dynamic> data) async {
    if (_token == null) throw Exception('Not authenticated');
    final response = await AdminApiService.post('/admin/subscriptions/assign', data, token: _token!);
    return response;
  }

  // ---- Cancel subscription ----
  Future<Map<String, dynamic>> cancelSubscription(String subscriptionId) async {
    if (_token == null) throw Exception('Not authenticated');
    final response = await AdminApiService.patch('/admin/subscriptions/$subscriptionId/cancel', {}, token: _token!);
    return response;
  }

  // ---- Record payment ----
  Future<Map<String, dynamic>> recordPayment(Map<String, dynamic> data) async {
    if (_token == null) throw Exception('Not authenticated');
    final response = await AdminApiService.post('/admin/payments', data, token: _token!);
    return response;
  }
}




