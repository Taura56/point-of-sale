import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../screens/expenses_screen.dart';
import '../../screens/reports_screen.dart';
import '../../services/api_service.dart';
import '../../services/token_service.dart';
import '../screens/repair_jobs_screen.dart';

class _RepairDashboardDisplay {
  const _RepairDashboardDisplay({
    required this.key,
    required this.label,
    required this.icon,
    this.isGraph = false,
  });

  final String key;
  final String label;
  final IconData icon;
  final bool isGraph;
}

class RepairDashboardScreen extends StatefulWidget {
  const RepairDashboardScreen({super.key, this.businessInfo = const {}});

  final Map<String, dynamic> businessInfo;

  @override
  State<RepairDashboardScreen> createState() => _RepairDashboardScreenState();
}

class _RepairDashboardScreenState extends State<RepairDashboardScreen> {
  static const List<_RepairDashboardDisplay> _displayOptions = [
    _RepairDashboardDisplay(
      key: 'repairDailyMoney',
      label: "Today's Total Money",
      icon: Icons.payments_outlined,
    ),
    _RepairDashboardDisplay(
      key: 'repairWeeklyTithe',
      label: 'Weekly Tithe (10%)',
      icon: Icons.volunteer_activism_outlined,
    ),
    _RepairDashboardDisplay(
      key: 'repairDailyExpenses',
      label: "Today's Expenses",
      icon: Icons.money_off_outlined,
    ),
    _RepairDashboardDisplay(
      key: 'repairWeeklyGraph',
      label: 'Weekly Repair Graph',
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
      final responseData = await Future.wait<dynamic>([
        ApiService.get(
          '/businesses/$businessId/dashboard/displays',
          token: token,
        ),
        _fetchRepairMetrics(businessId, token, todayStart, tomorrowStart),
        _fetchRepairMetrics(businessId, token, weekStart, nextWeekStart),
      ]);

      final displayResponse = responseData[0];
      final displayData = displayResponse is Map
          ? displayResponse['data']
          : null;
      final displays = displayData is Map ? displayData['displays'] : null;
      if (displays is! List ||
          displays.any(
            (display) =>
                display is! String ||
                !_displayOptions.any((option) => option.key == display),
          )) {
        throw Exception(
          'The Phone Repair dashboard returned invalid displays.',
        );
      }

      if (!mounted) return;
      setState(() {
        _selectedDisplays = List<String>.from(displays);
        _todayMetrics = responseData[1] as Map<String, dynamic>;
        _weeklyMetrics = responseData[2] as Map<String, dynamic>;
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

  Future<Map<String, dynamic>> _fetchRepairMetrics(
    String businessId,
    String token,
    DateTime start,
    DateTime end,
  ) async {
    final startDate = Uri.encodeQueryComponent(start.toUtc().toIso8601String());
    final endDate = Uri.encodeQueryComponent(end.toUtc().toIso8601String());
    final response = await ApiService.get(
      '/businesses/$businessId/repair/dashboard'
      '?startDate=$startDate&endDate=$endDate',
      token: token,
    );
    final data = response is Map ? response['data'] : null;
    if (data is! Map ||
        data['jobs'] is! Map ||
        data['expenses'] is! Map ||
        data['profit'] is! Map ||
        data['daily'] is! List) {
      throw Exception('The Phone Repair dashboard returned incomplete data.');
    }
    return Map<String, dynamic>.from(data);
  }

  Map<dynamic, dynamic> _section(Map<String, dynamic> metrics, String key) {
    final value = metrics[key];
    return value is Map ? value : const {};
  }

  double _amount(dynamic value) {
    final parsed = value is num
        ? value.toDouble()
        : double.tryParse(value?.toString() ?? '');
    return parsed != null && parsed.isFinite ? parsed : 0;
  }

  String _formatDashboardCurrency(dynamic value) {
    final amount = value is num
        ? value.toDouble()
        : double.tryParse(value?.toString() ?? '');
    if (amount == null || !amount.isFinite) return 'KSh —';
    final formattedAmount = amount % 1 == 0
        ? amount.toStringAsFixed(0)
        : amount.toStringAsFixed(2);
    return 'KSh $formattedAmount';
  }

  List<Map> _weeklyDailyMetrics() {
    final values = _weeklyMetrics['daily'];
    return values is List ? values.whereType<Map>().toList() : <Map>[];
  }

  Widget _buildMetricCard(_RepairDashboardDisplay display) {
    if (display.isGraph) return _buildWeeklyGraphCard(display);

    final todayJobs = _section(_todayMetrics, 'jobs');
    final todayExpenses = _section(_todayMetrics, 'expenses');
    final weeklyJobs = _section(_weeklyMetrics, 'jobs');
    final value = switch (display.key) {
      'repairDailyMoney' => todayJobs['repairCharges'],
      'repairWeeklyTithe' => _amount(weeklyJobs['repairCharges']) * 0.1,
      'repairDailyExpenses' => todayExpenses['total'],
      _ => null,
    };

    return _buildCard(
      display.label,
      _formatDashboardCurrency(value),
      display.icon,
      onRemove: _isSavingDisplays
          ? null
          : () => _saveDisplays(
              _selectedDisplays.where((key) => key != display.key).toList(),
            ),
    );
  }

  Widget _buildWeeklyGraphCard(_RepairDashboardDisplay display) {
    final daily = _weeklyDailyMetrics();
    final amounts = daily.map((day) => _amount(day['netRecorded'])).toList();
    final maxMagnitude = amounts.fold<double>(
      0,
      (largest, amount) => amount.abs() > largest ? amount.abs() : largest,
    );
    final weeklyProfit = _section(_weeklyMetrics, 'profit');

    return _buildCard(
      'Weekly Net Result',
      'Week total: ${_formatDashboardCurrency(weeklyProfit['net'])}',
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
                  _buildAxisLabel(_formatCompactCurrency(maxMagnitude)),
                  _buildAxisLabel(_formatCompactCurrency(maxMagnitude / 2)),
                  _buildAxisLabel(_formatDashboardCurrency(0)),
                ],
              ),
            ),
            Expanded(
              child: Column(
                children: [
                  Expanded(
                    child: CustomPaint(
                      painter: _RepairDailyChargesPainter(amounts: amounts),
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

  Widget _buildAxisLabel(String label) {
    return Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontSize: 9, color: Colors.blueGrey),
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
    return _formatDashboardCurrency(amount);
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
                "Today's total money uses repair charges on jobs opened today. "
                "Weekly tithe is 10% of this week's repair charges. The graph "
                'shows repair charges less recorded expenses; parts costs are '
                'not separately recorded.',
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
    final graphMetric = selectedMetrics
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

    if (graphMetric != null) {
      if (children.isNotEmpty) children.add(const SizedBox(height: 16));
      children.add(
        SizedBox(
          width: double.infinity,
          height: 300,
          child: _buildWeeklyGraphCard(graphMetric),
        ),
      );
    }

    return Column(children: children);
  }

  Widget _buildAddDisplayButton() {
    final availableDisplays = _displayOptions
        .where((display) => !_selectedDisplays.contains(display.key))
        .toList();

    return PopupMenuButton<String>(
      enabled:
          !_isSavingDisplays && !_isRefreshing && availableDisplays.isNotEmpty,
      onSelected: (display) {
        _saveDisplays([..._selectedDisplays, display]);
      },
      itemBuilder: (context) => availableDisplays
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
              availableDisplays.isEmpty ? 'All Added' : 'Add Display',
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
        '/businesses/$businessId/dashboard/displays',
        {'displays': displays},
        token: token,
      );
      final data = response is Map ? response['data'] : null;
      final savedDisplays = data is Map ? data['displays'] : null;
      if (savedDisplays is! List ||
          savedDisplays.any(
            (display) =>
                display is! String ||
                !_displayOptions.any((option) => option.key == display),
          )) {
        throw Exception('Unable to save dashboard displays.');
      }

      if (!mounted) return;
      setState(() => _selectedDisplays = List<String>.from(savedDisplays));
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
    final businessName = widget.businessInfo['name']?.toString().trim();
    final location = widget.businessInfo['location']?.toString().trim() ?? '';
    final phone = widget.businessInfo['phone']?.toString().trim() ?? '';
    final email = widget.businessInfo['email']?.toString().trim() ?? '';
    final details = <Widget>[
      if (location.isNotEmpty)
        _businessDetail(Icons.location_on_outlined, location),
      if (phone.isNotEmpty) _businessDetail(Icons.phone_outlined, phone),
      if (email.isNotEmpty) _businessDetail(Icons.email_outlined, email),
    ];
    final identity = Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: const Color(0xFF1565C0),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.storefront_outlined, color: Colors.white),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            businessName?.isNotEmpty == true ? businessName! : 'Your business',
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
    final typeBadge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Text(
        'Phone Repair',
        style: TextStyle(
          color: Color(0xFF1565C0),
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );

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
            if (constraints.maxWidth >= 760) {
              return Row(
                children: [
                  Expanded(flex: 2, child: identity),
                  const SizedBox(width: 16),
                  Expanded(child: Align(child: typeBadge)),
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
                typeBadge,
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
                    label: isCompact ? 'Repairs' : 'Repair Jobs',
                    icon: Icons.build_outlined,
                    onPressed: () => _openScreen(const RepairJobsScreen()),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildActionButton(
                    label: 'Expenses',
                    icon: Icons.money_off_outlined,
                    onPressed: () =>
                        _openScreen(const ExpensesScreen(isPhoneRepair: true)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildActionButton(
                    label: 'Reports',
                    icon: Icons.bar_chart,
                    onPressed: () =>
                        _openScreen(const ReportsScreen(isPhoneRepair: true)),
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

class _RepairDailyChargesPainter extends CustomPainter {
  const _RepairDailyChargesPainter({required this.amounts});

  final List<double> amounts;

  @override
  void paint(Canvas canvas, Size size) {
    if (amounts.isEmpty) return;
    final gridPaint = Paint()
      ..color = const Color(0xFFE3EAF1)
      ..strokeWidth = 1;
    for (final fraction in [0.0, 0.5, 1.0]) {
      final y = size.height * (1 - fraction);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final columnWidth = size.width / amounts.length;
    final barWidth = math.min(20.0, columnWidth * 0.5);
    final maximum = amounts.fold<double>(
      0,
      (largest, amount) => amount.abs() > largest ? amount.abs() : largest,
    );
    for (var index = 0; index < amounts.length; index++) {
      final amount = amounts[index];
      final barHeight = maximum == 0
          ? 0.0
          : (amount.abs() / maximum * size.height)
                .clamp(0.0, size.height)
                .toDouble();
      if (barHeight == 0) continue;

      final rect = Rect.fromLTWH(
        columnWidth * index + (columnWidth - barWidth) / 2,
        size.height - barHeight,
        barWidth,
        barHeight,
      );
      final barPaint = Paint()
        ..color = amount < 0 ? Colors.deepOrange : const Color(0xFF1565C0);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(4)),
        barPaint,
      );
    }
  }

  @override
  bool shouldRepaint(_RepairDailyChargesPainter oldDelegate) =>
      oldDelegate.amounts != amounts;
}
