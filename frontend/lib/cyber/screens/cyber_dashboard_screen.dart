import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../../screens/cyber_services_screen.dart';
import '../../screens/expenses_screen.dart';
import '../../screens/reports_screen.dart';
import '../../services/api_service.dart';
import '../../services/token_service.dart';

class _CyberDashboardDisplay {
  const _CyberDashboardDisplay({
    required this.key,
    required this.label,
    required this.icon,
    this.isGraph = false,
    this.isCurrency = true,
  });

  final String key;
  final String label;
  final IconData icon;
  final bool isGraph;
  final bool isCurrency;
}

class CyberDashboardScreen extends StatefulWidget {
  const CyberDashboardScreen({super.key, this.businessInfo = const {}});

  final Map<String, dynamic> businessInfo;

  @override
  State<CyberDashboardScreen> createState() => _CyberDashboardScreenState();
}

class _CyberDashboardScreenState extends State<CyberDashboardScreen> {
  static const List<_CyberDashboardDisplay> _displayOptions = [
    _CyberDashboardDisplay(
      key: 'cyberDailyIncome',
      label: "Today's Total Income",
      icon: Icons.payments_outlined,
    ),
    _CyberDashboardDisplay(
      key: 'cyberWeeklyTithe',
      label: 'Weekly Tithe (10%)',
      icon: Icons.volunteer_activism_outlined,
    ),
    _CyberDashboardDisplay(
      key: 'cyberDailyExpenses',
      label: "Today's Expenses",
      icon: Icons.money_off_outlined,
    ),
    _CyberDashboardDisplay(
      key: 'cyberDailyProfit',
      label: "Today's Net Profit",
      icon: Icons.account_balance_wallet_outlined,
    ),
    _CyberDashboardDisplay(
      key: 'cyberDailyTransactions',
      label: "Today's Transactions",
      icon: Icons.receipt_long_outlined,
      isCurrency: false,
    ),
    _CyberDashboardDisplay(
      key: 'cyberWeeklyGraph',
      label: 'Weekly Net Profit',
      icon: Icons.bar_chart,
      isGraph: true,
    ),
  ];

  Map<String, dynamic> _todayMetrics = {};
  Map<String, dynamic> _weeklyMetrics = {};
  List<String> _selectedDisplays = [];
  bool _isLoading = true;
  bool _isRefreshing = false;
  bool _isSavingDisplays = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    fetchDashboard();
  }

  Future<void> fetchDashboard({bool refresh = false}) async {
    if (!mounted) return;
    setState(() {
      _isLoading = !refresh;
      _isRefreshing = refresh;
      _errorMessage = null;
    });

    try {
      final token = await TokenService.getToken();
      final businessId = await TokenService.getBusinessId();
      if (token == null || businessId == null || businessId.isEmpty) {
        throw Exception('Login information not found. Please log in again.');
      }

      final now = DateTime.now();
      final todayStart = DateTime(now.year, now.month, now.day);
      final tomorrowStart = todayStart.add(const Duration(days: 1));
      final weekStart = DateTime(
        now.year,
        now.month,
        now.day - now.weekday % 7,
      );
      final nextWeekStart = weekStart.add(const Duration(days: 7));
      final responses = await Future.wait<dynamic>([
        ApiService.get(
          '/businesses/$businessId/cyber/dashboard/displays',
          token: token,
        ),
        _fetchMetrics(businessId, token, todayStart, tomorrowStart),
        _fetchMetrics(businessId, token, weekStart, nextWeekStart),
      ]);

      final displayResponse = responses[0];
      final displayData = displayResponse is Map
          ? displayResponse['data']
          : null;
      final displays = displayData is Map ? displayData['displays'] : null;
      final todayMetrics = responses[1];
      final weeklyMetrics = responses[2];
      if (displays is! List ||
          displays.any(
            (display) =>
                display is! String ||
                !_displayOptions.any((option) => option.key == display),
          ) ||
          todayMetrics is! Map ||
          todayMetrics['summary'] is! Map ||
          weeklyMetrics is! Map ||
          weeklyMetrics['summary'] is! Map ||
          weeklyMetrics['daily'] is! List ||
          weeklyMetrics['daily'].length != 7 ||
          weeklyMetrics['daily'].any((day) => day is! Map)) {
        throw Exception('The Cyber dashboard returned incomplete data.');
      }

      if (!mounted) return;
      setState(() {
        _selectedDisplays = List<String>.from(displays);
        _todayMetrics = Map<String, dynamic>.from(todayMetrics);
        _weeklyMetrics = Map<String, dynamic>.from(weeklyMetrics);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error is ApiException
            ? error.message
            : error.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isRefreshing = false;
        });
      }
    }
  }

  Future<Map<String, dynamic>> _fetchMetrics(
    String businessId,
    String token,
    DateTime start,
    DateTime end,
  ) async {
    final startDate = Uri.encodeQueryComponent(start.toUtc().toIso8601String());
    final endDate = Uri.encodeQueryComponent(end.toUtc().toIso8601String());
    final response = await ApiService.get(
      '/businesses/$businessId/cyber/dashboard'
      '?startDate=$startDate&endDate=$endDate',
      token: token,
    );
    final data = response is Map ? response['data'] : null;
    if (data is! Map || data['summary'] is! Map || data['daily'] is! List) {
      throw Exception('The Cyber dashboard returned incomplete data.');
    }
    return Map<String, dynamic>.from(data);
  }

  Map<dynamic, dynamic> _summary(Map<String, dynamic> metrics) {
    final value = metrics['summary'];
    return value is Map ? value : const {};
  }

  double _amount(dynamic value) {
    final parsed = value is num
        ? value.toDouble()
        : double.tryParse(value?.toString() ?? '');
    return parsed != null && parsed.isFinite ? parsed : 0;
  }

  String _formatCurrency(dynamic value) {
    final amount = value is num
        ? value.toDouble()
        : double.tryParse(value?.toString() ?? '');
    if (amount == null || !amount.isFinite) return 'KSh —';
    final formatted = amount % 1 == 0
        ? amount.toStringAsFixed(0)
        : amount.toStringAsFixed(2);
    return 'KSh $formatted';
  }

  Widget _buildMetricCard(_CyberDashboardDisplay display) {
    if (display.isGraph) return _buildWeeklyGraphCard(display);
    final summary = _summary(_todayMetrics);
    final value = switch (display.key) {
      'cyberDailyIncome' => summary['income'],
      'cyberWeeklyTithe' => _amount(_summary(_weeklyMetrics)['income']) * 0.1,
      'cyberDailyExpenses' => summary['expenses'],
      'cyberDailyProfit' => summary['netProfit'],
      'cyberDailyTransactions' => summary['transactionCount'],
      _ => null,
    };
    final displayValue = display.isCurrency
        ? _formatCurrency(value)
        : (value is num ? value.toInt().toString() : '0');

    return _buildCard(
      display.label,
      displayValue,
      display.icon,
      onRemove: _isSavingDisplays
          ? null
          : () => _saveDisplays(
              _selectedDisplays.where((key) => key != display.key).toList(),
            ),
    );
  }

  Widget _buildWeeklyGraphCard(_CyberDashboardDisplay display) {
    final days = _weeklyMetrics['daily'] is List
        ? List<Map>.from(_weeklyMetrics['daily'] as List)
        : <Map>[];
    final profits = days.map((day) => _amount(day['profit'])).toList();
    final maxValue = profits.fold<double>(
      0,
      (largest, amount) => amount > largest ? amount : largest,
    );
    final weeklyProfit = _summary(_weeklyMetrics)['netProfit'];

    return _buildCard(
      display.label,
      'Week total: ${_formatCurrency(weeklyProfit)}',
      display.icon,
      onRemove: _isSavingDisplays
          ? null
          : () => _saveDisplays(
              _selectedDisplays.where((key) => key != display.key).toList(),
            ),
      additionalContent: SizedBox(
        height: 150,
        child: Row(
          children: [
            SizedBox(
              width: 62,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildAxisLabel(_formatCompactCurrency(maxValue)),
                  _buildAxisLabel(_formatCompactCurrency(maxValue / 2)),
                  _buildAxisLabel(_formatCurrency(0)),
                ],
              ),
            ),
            Expanded(
              child: Column(
                children: [
                  Expanded(
                    child: CustomPaint(
                      painter: _CyberProfitBarPainter(values: profits),
                      child: const SizedBox.expand(),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children:
                        const ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']
                            .map(
                              (day) => Expanded(
                                child: Text(
                                  day,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 10),
                                ),
                              ),
                            )
                            .toList(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatCompactCurrency(num value) {
    final amount = value.toDouble();
    if (amount.abs() >= 1000000) {
      return 'KSh ${(amount / 1000000).toStringAsFixed(1)}m';
    }
    if (amount.abs() >= 1000) {
      return 'KSh ${(amount / 1000).toStringAsFixed(1)}k';
    }
    return _formatCurrency(amount);
  }

  Widget _buildAxisLabel(String label) {
    return Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontSize: 9, color: Colors.blueGrey),
    );
  }

  Widget _buildOverview() {
    return RefreshIndicator(
      onRefresh: () => fetchDashboard(refresh: true),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 900;
          final columns = isWide
              ? 4
              : constraints.maxWidth >= 600
              ? 3
              : 2;
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(24),
            children: [
              _buildBusinessInfoCard(),
              const SizedBox(height: 28),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Dashboard Displays',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  _buildAddDisplayButton(),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Weekly tithe is 10% of recorded Cyber service income. '
                'Income includes paid service transactions and saved service entries; '
                'net profit subtracts recorded expenses.',
                style: TextStyle(color: Colors.blueGrey.shade700, fontSize: 12),
              ),
              const SizedBox(height: 16),
              _selectedDisplays.isEmpty
                  ? _buildEmptyDisplayState()
                  : _buildSelectedDisplays(columns: columns, isWide: isWide),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSelectedDisplays({required int columns, required bool isWide}) {
    final selectedMetrics = _displayOptions
        .where((display) => _selectedDisplays.contains(display.key))
        .toList();
    final graph = selectedMetrics
        .where((display) => display.isGraph)
        .firstOrNull;
    final regularMetrics = selectedMetrics
        .where((display) => !display.isGraph)
        .toList();
    final children = <Widget>[];

    if (regularMetrics.isNotEmpty) {
      children.add(
        GridView.count(
          crossAxisCount: columns,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          childAspectRatio: isWide
              ? 1.5
              : columns == 2
              ? 0.95
              : 1.25,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: regularMetrics.map(_buildMetricCard).toList(),
        ),
      );
    }
    if (graph != null) {
      if (children.isNotEmpty) children.add(const SizedBox(height: 16));
      children.add(
        SizedBox(
          width: double.infinity,
          height: 300,
          child: _buildWeeklyGraphCard(graph),
        ),
      );
    }
    return Column(children: children);
  }

  Widget _buildAddDisplayButton() {
    final available = _displayOptions
        .where((display) => !_selectedDisplays.contains(display.key))
        .toList();

    return PopupMenuButton<String>(
      enabled: !_isSavingDisplays && !_isRefreshing && available.isNotEmpty,
      onSelected: (display) => _saveDisplays([..._selectedDisplays, display]),
      itemBuilder: (context) => available
          .map(
            (display) =>
                PopupMenuItem(value: display.key, child: Text(display.label)),
          )
          .toList(),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF1565C0),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_isSavingDisplays || _isRefreshing)
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            else
              const Icon(Icons.add, color: Colors.white, size: 18),
            const SizedBox(width: 6),
            Text(
              available.isEmpty ? 'All Added' : 'Add Display',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 2),
            const Icon(Icons.arrow_drop_down, color: Colors.white),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyDisplayState() {
    return Card(
      elevation: 0,
      color: const Color(0xFFF7FAFD),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFDCE6EF)),
      ),
      child: const SizedBox(
        width: double.infinity,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 20, vertical: 28),
          child: Column(
            children: [
              Icon(
                Icons.dashboard_customize_outlined,
                size: 34,
                color: Color(0xFF7890A5),
              ),
              SizedBox(height: 10),
              Text(
                'Your dashboard is ready to customize',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF405A73),
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Use Add Display to choose which dashboard cards to show.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF607D8B)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _saveDisplays(List<String> displays) async {
    if (_isSavingDisplays) return;
    setState(() => _isSavingDisplays = true);
    try {
      final token = await TokenService.getToken();
      final businessId = await TokenService.getBusinessId();
      if (token == null || businessId == null || businessId.isEmpty) {
        throw Exception('Login information not found. Please log in again.');
      }
      final response = await ApiService.patch(
        '/businesses/$businessId/cyber/dashboard/displays',
        {'displays': displays},
        token: token,
      );
      final data = response is Map ? response['data'] : null;
      final saved = data is Map ? data['displays'] : null;
      if (saved is! List ||
          saved.any(
            (display) =>
                display is! String ||
                !_displayOptions.any((option) => option.key == display),
          )) {
        throw Exception('Unable to save dashboard displays.');
      }
      if (!mounted) return;
      setState(() => _selectedDisplays = List<String>.from(saved));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is ApiException
                ? error.message
                : error.toString().replaceFirst('Exception: ', ''),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSavingDisplays = false);
    }
  }

  Widget _buildBusinessInfoCard() {
    final name = widget.businessInfo['name']?.toString().trim();
    final location = widget.businessInfo['location']?.toString().trim() ?? '';
    final phone = widget.businessInfo['phone']?.toString().trim() ?? '';

    return Card(
      elevation: 0,
      color: const Color(0xFFEAF3FF),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFD5E6FA)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final identity = Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1565C0),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.storefront_outlined,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    name?.isNotEmpty == true ? name! : 'Your business',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF17324D),
                    ),
                  ),
                ),
              ],
            );
            final badge = Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Text(
                'Cyber Café',
                style: TextStyle(
                  color: Color(0xFF1565C0),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            );
            final details = <Widget>[
              if (location.isNotEmpty)
                _businessDetail(Icons.location_on_outlined, location),
              if (phone.isNotEmpty)
                _businessDetail(Icons.phone_outlined, phone),
            ];
            if (constraints.maxWidth >= 760) {
              return Row(
                children: [
                  Expanded(flex: 2, child: identity),
                  const SizedBox(width: 16),
                  Expanded(child: Align(child: badge)),
                  for (final detail in details) ...[
                    const SizedBox(width: 16),
                    Expanded(child: detail),
                  ],
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                identity,
                const SizedBox(height: 14),
                badge,
                if (details.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  ...details,
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _businessDetail(IconData icon, String value) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Icon(icon, size: 16, color: const Color(0xFF56738F)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, color: Color(0xFF405A73)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard(
    String title,
    String value,
    IconData icon, {
    VoidCallback? onRemove,
    Widget? additionalContent,
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 30, color: const Color(0xFF1565C0)),
                const SizedBox(height: 10),
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13, color: Colors.grey),
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    value,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (additionalContent != null) ...[
                  const SizedBox(height: 10),
                  additionalContent,
                ],
              ],
            ),
          ),
          if (onRemove != null)
            Positioned(
              top: 0,
              right: 0,
              child: IconButton(
                tooltip: 'Remove display',
                visualDensity: VisualDensity.compact,
                onPressed: onRemove,
                icon: const Icon(Icons.close, size: 18),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDashboardActions() {
    return SafeArea(
      top: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < 440;
          return Container(
            color: Colors.white,
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: _buildActionButton(
                    label: isCompact ? 'Services' : 'Cyber Services',
                    icon: Icons.computer,
                    onPressed: () => _openScreen(const CyberServicesScreen()),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildActionButton(
                    label: 'Expenses',
                    icon: Icons.money_off_outlined,
                    onPressed: () =>
                        _openScreen(const ExpensesScreen(isCyber: true)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildActionButton(
                    label: 'Reports',
                    icon: Icons.bar_chart,
                    onPressed: () =>
                        _openScreen(const ReportsScreen(isCyber: true)),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildActionButton({
    required String label,
    required IconData icon,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      height: 48,
      child: FilledButton.tonalIcon(
        onPressed: onPressed,
        icon: Icon(icon, size: 18),
        label: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          softWrap: false,
          style: const TextStyle(fontSize: 12),
        ),
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFF1565C0),
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 6),
        ),
      ),
    );
  }

  Future<void> _openScreen(Widget screen) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (context) => screen),
    );
    if (mounted) await fetchDashboard(refresh: true);
  }

  Widget _workspaceBody() {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.red),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: fetchDashboard,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }
    return Column(
      children: [
        Expanded(child: _buildOverview()),
        _buildDashboardActions(),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => _workspaceBody();
}

class _CyberProfitBarPainter extends CustomPainter {
  const _CyberProfitBarPainter({required this.values});

  final List<double> values;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final gridPaint = Paint()
      ..color = const Color(0xFFE3EAF1)
      ..strokeWidth = 1;
    for (final fraction in [0.0, 0.5, 1.0]) {
      final y = size.height * fraction;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final maxValue = values.fold<double>(
      0,
      (largest, value) => value > largest ? value : largest,
    );
    final scale = maxValue == 0 ? 1 : maxValue;
    final slotWidth = size.width / values.length;
    final barWidth = math.min(20.0, slotWidth * 0.5);
    final barPaint = Paint()..color = const Color(0xFF1565C0);

    for (var index = 0; index < values.length; index++) {
      final value = values[index];
      if (value <= 0) continue;

      final barHeight = value / scale * size.height;
      final left = index * slotWidth + (slotWidth - barWidth) / 2;
      final rect = Rect.fromLTWH(
        left,
        size.height - barHeight,
        barWidth,
        barHeight,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(4)),
        barPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CyberProfitBarPainter oldDelegate) =>
      !listEquals(values, oldDelegate.values);
}
