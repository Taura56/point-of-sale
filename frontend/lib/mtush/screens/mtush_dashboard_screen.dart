import 'package:flutter/material.dart';

import '../../services/token_service.dart';
import '../services/mtush_service.dart';

class MtushDashboardScreen extends StatefulWidget {
  const MtushDashboardScreen({super.key});

  @override
  State<MtushDashboardScreen> createState() => _MtushDashboardScreenState();
}

class _MtushDashboardScreenState extends State<MtushDashboardScreen> {
  String? _token;
  String? _businessId;
  String? _role;
  Map<String, dynamic> _businessInfo = {};
  Map<String, dynamic> _todayMetrics = {};
  List<dynamic> _orders = [];
  List<dynamic> _products = [];
  bool _isLoading = true;
  String? _errorMessage;

  bool get _canManageMtush => _role == 'owner' || _role == 'manager';
  String get _todayStart {
    final now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }

  String get _todayEnd => _todayStart;

  @override
  void initState() {
    super.initState();
    _loadWorkspace();
  }

  Future<void> _loadWorkspace({bool refresh = false}) async {
    if (!mounted) return;
    setState(() {
      _isLoading = !refresh;
      _errorMessage = null;
    });

    try {
      _token = await TokenService.getToken();
      _businessId = await TokenService.getBusinessId();
      if (_token == null || _businessId == null || _businessId!.isEmpty) {
        throw Exception('Login information not found. Please log in again.');
      }

      final settingsResponse = await MtushService.get(
        '/businesses/settings',
        token: _token,
      );
      final settingsData = settingsResponse is Map
          ? settingsResponse['data']
          : null;
      _role = settingsData is Map ? settingsData['role']?.toString() : null;
      final business = settingsData is Map ? settingsData['business'] : null;
      if (_role == null) {
        throw Exception('Unable to determine your Mtush business role.');
      }

      final responses = await Future.wait([
        MtushService.getInstallmentOrders(businessId: _businessId!),
        MtushService.get('/businesses/inventory', token: _token),
        if (_canManageMtush) ...[
          MtushService.getMtushDashboard(
            businessId: _businessId!,
            startDate: _todayStart,
            endDate: _todayEnd,
          ),
        ],
      ]);

      final orders = responses[0] is Map ? responses[0]['orders'] : null;
      final products = responses[1] is Map ? responses[1]['items'] : null;
      final hasManagementAccess = _canManageMtush;
      final dashboard = hasManagementAccess && responses[2] is Map
          ? responses[2]['metrics']
          : <String, dynamic>{};

      if (dashboard is! Map || orders is! List || products is! List) {
        throw Exception('The Mtush workspace returned incomplete data.');
      }

      if (!mounted) return;
      setState(() {
        _businessInfo = business is Map
            ? Map<String, dynamic>.from(business)
            : {};
        _todayMetrics = Map<String, dynamic>.from(dashboard);
        _orders = List<dynamic>.from(orders);
        _products = List<dynamic>.from(products);
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error is MtushApiException
            ? error.message
            : error.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mtush Dashboard')),
      body: RefreshIndicator(
        onRefresh: () => _loadWorkspace(refresh: true),
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _errorMessage != null
            ? ListView(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      _errorMessage!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
                ],
              )
            : ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  Text(
                    _businessInfo['name']?.toString() ?? 'Mtush Workspace',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 16),
                  Text('Orders: ${_orders.length}'),
                  const SizedBox(height: 8),
                  Text('Products: ${_products.length}'),
                  if (_canManageMtush) ...[
                    const SizedBox(height: 8),
                    Text('Today metrics: $_todayMetrics'),
                  ],
                ],
              ),
      ),
    );
  }
}
