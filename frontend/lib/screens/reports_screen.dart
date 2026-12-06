import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../services/token_service.dart';
import '../widgets/date_period_filter.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({
    super.key,
    this.isMtush = false,
    this.isPhoneRepair = false,
    this.isCyber = false,
    this.isMixed = false,
  });

  final bool isMtush;
  final bool isPhoneRepair;
  final bool isCyber;
  final bool isMixed;

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  DatePeriodSelection _dateSelection = DatePeriodSelection(
    period: DatePeriod.day,
    anchorDate: DateTime.now(),
  );

  List<dynamic> transactions = [];
  List<dynamic> productSales = [];
  List<dynamic> serviceEntries = [];
  List<dynamic> expenses = [];
  List<dynamic> repairJobs = [];
  List<dynamic> inventoryItems = [];
  Map<String, dynamic> mtushMetrics = {};
  Map<String, dynamic> repairMetrics = {};
  Map<String, dynamic> cyberMetrics = {};
  Map<String, dynamic> mixedMetrics = {};
  List<String> mixedEnabledModules = [];
  Map<String, String> sectionErrors = {};
  bool isLoading = true;
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    fetchReports();
  }

  String _formatError(Object error) {
    if (error is ApiException) return error.message;
    return error.toString().replaceFirst('Exception: ', '');
  }

  DateTime _periodStart() {
    final date = _dateSelection.date;
    switch (_dateSelection.period) {
      case DatePeriod.day:
        return date;
      case DatePeriod.week:
        return DateTime(date.year, date.month, date.day - (date.weekday % 7));
      case DatePeriod.month:
        return DateTime(date.year, date.month, 1);
    }
  }

  DateTime _periodEnd() {
    final start = _periodStart();
    switch (_dateSelection.period) {
      case DatePeriod.day:
        return start
            .add(const Duration(days: 1))
            .subtract(const Duration(milliseconds: 1));
      case DatePeriod.week:
        return start
            .add(const Duration(days: 7))
            .subtract(const Duration(milliseconds: 1));
      case DatePeriod.month:
        return DateTime(
          start.year,
          start.month + 1,
        ).subtract(const Duration(milliseconds: 1));
    }
  }

  DateTime _periodEndExclusive() {
    final start = _periodStart();
    switch (_dateSelection.period) {
      case DatePeriod.day:
        return start.add(const Duration(days: 1));
      case DatePeriod.week:
        return start.add(const Duration(days: 7));
      case DatePeriod.month:
        return DateTime(start.year, start.month + 1, 1);
    }
  }

  String get _mtushReportEndpoint {
    final startDate = Uri.encodeQueryComponent(
      _periodStart().toUtc().toIso8601String(),
    );
    final endDate = Uri.encodeQueryComponent(
      _periodEnd().toUtc().toIso8601String(),
    );
    return 'mtush/reports?startDate=$startDate&endDate=$endDate';
  }

  String get _repairReportEndpoint {
    final startDate = Uri.encodeQueryComponent(
      _periodStart().toUtc().toIso8601String(),
    );
    final endDate = Uri.encodeQueryComponent(
      _periodEndExclusive().toUtc().toIso8601String(),
    );
    return 'repair/reports?startDate=$startDate&endDate=$endDate';
  }

  String get _cyberReportEndpoint {
    final startDate = Uri.encodeQueryComponent(
      _periodStart().toUtc().toIso8601String(),
    );
    final endDate = Uri.encodeQueryComponent(
      _periodEndExclusive().toUtc().toIso8601String(),
    );
    return 'cyber/reports?startDate=$startDate&endDate=$endDate';
  }

  void _onDateSelectionChanged(DatePeriodSelection selection) {
    setState(() {
      _dateSelection = selection;
    });
    if (widget.isMtush ||
        widget.isPhoneRepair ||
        widget.isCyber ||
        widget.isMixed) {
      fetchReports(refresh: true);
    }
  }

  Future<void> fetchReports({bool refresh = false}) async {
    if (!mounted) return;

    setState(() {
      if (!refresh) isLoading = true;
      errorMessage = null;
      sectionErrors = {};
    });

    try {
      final token = await TokenService.getToken();
      final businessId = await TokenService.getBusinessId();
      if (token == null || businessId == null) {
        throw Exception('Login information not found. Please log in again.');
      }

      if (widget.isMixed) {
        final startDate = Uri.encodeQueryComponent(
          _periodStart().toUtc().toIso8601String(),
        );
        final endDate = Uri.encodeQueryComponent(
          _periodEndExclusive().toUtc().toIso8601String(),
        );
        final response = await ApiService.get(
          '/businesses/$businessId/dashboard/summary'
          '?startDate=$startDate&endDate=$endDate',
          token: token,
        );
        final data = response is Map ? response['data'] : null;
        if (data is! Map ||
            data['combined'] is! Map ||
            data['businesses'] is! List ||
            data['enabledModules'] is! List ||
            data['enabledModules'].any(
              (module) =>
                  module is! String ||
                  ![
                    'cybercafe',
                    'phone_repair',
                    'accessories_shop',
                    'mtush',
                  ].contains(module),
            )) {
          throw Exception('Unable to load Mixed Business report data.');
        }

        final enabledModules = List<String>.from(data['enabledModules']);
        Map<String, dynamic> loadedMtushMetrics = {};
        Map<String, dynamic> loadedRepairMetrics = {};
        Map<String, dynamic> loadedCyberMetrics = {};
        final moduleErrors = <String, String>{};

        Future<void> loadModuleReport(String module) async {
          final endpoint = switch (module) {
            'mtush' => _mtushReportEndpoint,
            'phone_repair' => _repairReportEndpoint,
            'cybercafe' => _cyberReportEndpoint,
            _ => throw StateError('Unsupported Mixed Business module: $module'),
          };
          try {
            final response = await ApiService.get(
              '/businesses/$businessId/$endpoint',
              token: token,
            );
            final metrics = response is Map
                ? (module == 'mtush' ? response['metrics'] : response['data'])
                : null;
            if (metrics is! Map) {
              throw Exception('Unable to load $module report data.');
            }
            final parsedMetrics = Map<String, dynamic>.from(metrics);
            switch (module) {
              case 'mtush':
                if (parsedMetrics['revenue'] is! Map ||
                    parsedMetrics['profit'] is! Map ||
                    parsedMetrics['daily'] is! List) {
                  throw Exception('Unable to load Mtush report data.');
                }
                loadedMtushMetrics = parsedMetrics;
              case 'phone_repair':
                if (parsedMetrics['jobs'] is! Map ||
                    parsedMetrics['expenses'] is! Map ||
                    parsedMetrics['profit'] is! Map ||
                    parsedMetrics['daily'] is! List) {
                  throw Exception('Unable to load Phone Repair report data.');
                }
                loadedRepairMetrics = parsedMetrics;
              case 'cybercafe':
                if (parsedMetrics['summary'] is! Map ||
                    parsedMetrics['collections'] is! Map ||
                    parsedMetrics['daily'] is! List) {
                  throw Exception('Unable to load Cyber report data.');
                }
                loadedCyberMetrics = parsedMetrics;
            }
          } catch (error) {
            moduleErrors[module] = _formatError(error);
          }
        }

        await Future.wait(
          enabledModules
              .where((module) => module != 'accessories_shop')
              .map(loadModuleReport),
        );
        if (!mounted) return;
        setState(() {
          mixedMetrics = Map<String, dynamic>.from(data);
          mixedEnabledModules = enabledModules;
          mtushMetrics = loadedMtushMetrics;
          repairMetrics = loadedRepairMetrics;
          cyberMetrics = loadedCyberMetrics;
          sectionErrors = moduleErrors;
        });
        return;
      }

      if (widget.isCyber) {
        final response = await ApiService.get(
          '/businesses/$businessId/$_cyberReportEndpoint',
          token: token,
        );
        final metrics = response is Map ? response['data'] : null;
        if (metrics is! Map ||
            metrics['summary'] is! Map ||
            metrics['collections'] is! Map ||
            metrics['daily'] is! List) {
          throw Exception('Unable to load Cyber report data.');
        }
        if (!mounted) return;
        setState(() {
          cyberMetrics = Map<String, dynamic>.from(metrics);
        });
        return;
      }

      if (widget.isMtush) {
        final response = await ApiService.get(
          '/businesses/$businessId/$_mtushReportEndpoint',
          token: token,
        );
        final metrics = response is Map ? response['metrics'] : null;
        if (metrics is! Map) {
          throw Exception('Unable to load Mtush report data.');
        }
        if (!mounted) return;
        setState(() {
          mtushMetrics = Map<String, dynamic>.from(metrics);
        });
        return;
      }

      if (widget.isPhoneRepair) {
        final response = await ApiService.get(
          '/businesses/$businessId/$_repairReportEndpoint',
          token: token,
        );
        final metrics = response is Map ? response['data'] : null;
        if (metrics is! Map) {
          throw Exception('Unable to load Phone Repair report data.');
        }
        if (!mounted) return;
        setState(() {
          repairMetrics = Map<String, dynamic>.from(metrics);
        });
        return;
      }

      final loadedSectionErrors = <String, String>{};
      Future<List<dynamic>> loadSection(
        String section,
        String endpoint,
        String responseKey,
      ) async {
        try {
          final response = await ApiService.get(
            '/businesses/$businessId/$endpoint',
            token: token,
          );
          final values = response is Map ? response[responseKey] : null;
          if (values is! List) {
            throw Exception('Unable to load $section report data.');
          }
          return List<dynamic>.from(values);
        } catch (error) {
          loadedSectionErrors[section] = _formatError(error);
          return [];
        }
      }

      final results = await Future.wait<List<dynamic>>([
        loadSection('transactions', 'transactions', 'data'),
        loadSection('product sales', 'product-sales', 'sales'),
        loadSection('cyber services', 'service-entries', 'entries'),
        loadSection('expenses', 'expenses', 'expenses'),
        loadSection('repairs', 'repairs', 'data'),
        loadSection('inventory', 'inventory', 'items'),
      ]);

      if (!mounted) return;
      setState(() {
        transactions = results[0];
        productSales = results[1];
        serviceEntries = results[2];
        expenses = results[3];
        repairJobs = results[4];
        inventoryItems = results[5];
        sectionErrors = loadedSectionErrors;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        errorMessage = _formatError(error);
      });
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  List<dynamic> _paidRecords(List<dynamic> records) {
    return _dateSelection.filterEntries(records).where((record) {
      if (record is! Map) return false;
      final status = record['paymentStatus']?.toString();
      return status == null || status == 'paid';
    }).toList();
  }

  List<dynamic> get _filteredServiceEntries =>
      _dateSelection.filterEntries(serviceEntries);

  List<dynamic> get _filteredExpenses =>
      _dateSelection.filterEntries(expenses, dateField: 'expenseDate');

  List<dynamic> get _filteredRepairJobs =>
      _dateSelection.filterEntries(repairJobs);

  List<dynamic> get _paidTransactions => _paidRecords(transactions);

  List<dynamic> get _paidProductSales => _paidRecords(productSales);

  double _amount(dynamic value) {
    final parsed = value is num
        ? value.toDouble()
        : double.tryParse(value?.toString() ?? '');
    return parsed != null && parsed.isFinite ? parsed : 0;
  }

  Map<dynamic, dynamic> _mtushSection(String key) {
    final value = mtushMetrics[key];
    return value is Map ? value : const {};
  }

  double _mtushAmount(String section, String key) {
    return _amount(_mtushSection(section)[key]);
  }

  Map<dynamic, dynamic> _repairSection(String key) {
    final value = repairMetrics[key];
    return value is Map ? value : const {};
  }

  double _repairAmount(String section, String key) {
    return _amount(_repairSection(section)[key]);
  }

  int _repairCount(String section, String key) {
    return _repairAmount(section, key).toInt();
  }

  int _mtushCount(String section, String key) {
    return _mtushAmount(section, key).toInt();
  }

  Map<dynamic, dynamic> _cyberSection(String key) {
    final value = cyberMetrics[key];
    return value is Map ? value : const {};
  }

  Map<dynamic, dynamic> _cyberNestedSection(String parent, String key) {
    final value = _cyberSection(parent)[key];
    return value is Map ? value : const {};
  }

  List<Map> _cyberRows(String key) {
    final value = cyberMetrics[key];
    return value is List ? value.whereType<Map>().toList() : <Map>[];
  }

  double _cyberAmount(String section, String key) {
    return _amount(_cyberSection(section)[key]);
  }

  double _sum(Iterable<dynamic> records, String amountField) {
    var total = 0.0;
    for (final record in records) {
      if (record is Map) total += _amount(record[amountField]);
    }
    return total;
  }

  double _salesAmount(dynamic record) {
    if (record is! Map) return 0;
    return _amount(
      record.containsKey('productName')
          ? record['profitAmount']
          : record['totalAmount'],
    );
  }

  String _formatCurrency(num value) {
    final amount = value.toDouble();
    final formattedAmount = amount % 1 == 0
        ? amount.toStringAsFixed(0)
        : amount.toStringAsFixed(2);
    return 'KSh $formattedAmount';
  }

  Widget _buildSectionTitle(String title, {String? subtitle}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: TextStyle(color: Colors.blueGrey.shade700, fontSize: 13),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDataError(String section) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            sectionErrors[section]!,
            style: const TextStyle(color: Colors.red),
          ),
          TextButton(
            onPressed: () => fetchReports(refresh: true),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildPartialDataNotice() {
    return Card(
      color: const Color(0xFFFFF8E1),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.info_outline, color: Color(0xFF8D6E00)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Some report sources could not be loaded. Totals exclude '
                'unavailable data.',
                style: TextStyle(color: Colors.brown.shade800),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Card(
      elevation: 2,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFE3F2FD)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: const Color(0xFFE3F2FD),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: Colors.blueGrey.shade700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCards() {
    if (widget.isMixed) return _buildMixedSummaryCards();
    if (widget.isMtush) return _buildMtushSummaryCards();
    if (widget.isPhoneRepair) return _buildRepairSummaryCards();
    if (widget.isCyber) return _buildCyberSummaryCards();

    final income =
        _sum(_paidTransactions, 'totalAmount') +
        _sum(_paidProductSales, 'profitAmount') +
        _sum(_filteredServiceEntries, 'totalPrice') +
        _sum(_filteredRepairJobs, 'amountPaid');
    final expenseTotal = _dateSelection.totalFor(
      expenses,
      'amount',
      dateField: 'expenseDate',
    );
    final incomeIncomplete = [
      'transactions',
      'product sales',
      'cyber services',
      'repairs',
    ].any(sectionErrors.containsKey);
    final expenseIncomplete = sectionErrors.containsKey('expenses');
    final balanceIncomplete = incomeIncomplete || expenseIncomplete;
    final width = (MediaQuery.sizeOf(context).width - 32)
        .clamp(0.0, 1000.0)
        .toDouble();
    final columns = width >= 900
        ? 3
        : width >= 600
        ? 2
        : 1;
    final cardWidth = columns == 1
        ? width
        : (width - (columns - 1) * 12) / columns;

    return Wrap(
      spacing: 12,
      runSpacing: 4,
      children: [
        SizedBox(
          width: cardWidth,
          child: _buildMetricCard(
            title: incomeIncomplete ? 'Total Income (partial)' : 'Total Income',
            value: _formatCurrency(income),
            icon: Icons.trending_up,
            color: const Color(0xFF1565C0),
          ),
        ),
        SizedBox(
          width: cardWidth,
          child: _buildMetricCard(
            title: expenseIncomplete ? 'Expenses (partial)' : 'Expenses',
            value: _formatCurrency(expenseTotal),
            icon: Icons.money_off,
            color: Colors.deepOrange,
          ),
        ),
        SizedBox(
          width: cardWidth,
          child: _buildMetricCard(
            title: balanceIncomplete
                ? 'After Expenses (partial)'
                : 'After Expenses',
            value: _formatCurrency(income - expenseTotal),
            icon: Icons.account_balance_wallet,
            color: const Color(0xFF2E7D32),
          ),
        ),
      ],
    );
  }

  Widget _buildMixedSummaryCards() {
    final combined = mixedMetrics['combined'] is Map
        ? mixedMetrics['combined'] as Map
        : const <String, dynamic>{};
    final metrics = [
      (
        "Total Income",
        _formatCurrency(_amount(combined['income'])),
        Icons.payments_outlined,
        const Color(0xFF1565C0),
      ),
      (
        "Total Expenses",
        _formatCurrency(_amount(combined['expenses'])),
        Icons.money_off,
        Colors.red,
      ),
      (
        "Net Profit",
        _formatCurrency(_amount(combined['profit'])),
        Icons.trending_up,
        const Color(0xFF2E7D32),
      ),
      (
        "Transactions",
        _amount(combined['transactionCount']).toInt().toString(),
        Icons.receipt_long_outlined,
        const Color(0xFF56738F),
      ),
    ];
    final width = (MediaQuery.sizeOf(context).width - 32)
        .clamp(0.0, 1000.0)
        .toDouble();
    final columns = width >= 900
        ? 4
        : width >= 600
        ? 2
        : 1;
    final cardWidth = columns == 1
        ? width
        : (width - (columns - 1) * 12) / columns;
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: metrics
          .map(
            (metric) => SizedBox(
              width: cardWidth,
              child: _buildMetricCard(
                title: metric.$1,
                value: metric.$2,
                icon: metric.$3,
                color: metric.$4,
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _buildMixedModuleBreakdown() {
    final modules = mixedMetrics['businesses'] is List
        ? (mixedMetrics['businesses'] as List).whereType<Map>().toList()
        : <Map>[];
    return _buildReportCard(
      'Module Performance',
      modules
          .map(
            (module) => ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(module['name']?.toString() ?? 'Business module'),
              subtitle: Text(
                'Income ${_formatCurrency(_amount(module['income']))} · '
                'Expenses ${_formatCurrency(_amount(module['expenses']))} · '
                'Profit ${_formatCurrency(_amount(module['profit']))}',
              ),
              trailing: Text(
                '${_amount(module['transactionCount']).toInt()} transactions',
              ),
            ),
          )
          .toList(),
    );
  }

  List<Widget> _buildMixedModuleReports() {
    final sections = <Widget>[];

    if (mixedEnabledModules.contains('accessories_shop')) {
      Map? accessoriesSummary;
      final businesses = mixedMetrics['businesses'];
      if (businesses is List) {
        for (final business in businesses.whereType<Map>()) {
          if (business['key'] == 'accessories_shop') {
            accessoriesSummary = business;
            break;
          }
        }
      }

      sections.add(_buildSectionTitle('Accessories Shop Performance'));
      sections.add(
        _buildReportCard('Accessories Sales', [
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              'Income ${_formatCurrency(_amount(accessoriesSummary?['income']))}',
            ),
            subtitle: Text(
              'Expenses ${_formatCurrency(_amount(accessoriesSummary?['expenses']))} · '
              'Profit ${_formatCurrency(_amount(accessoriesSummary?['profit']))}',
            ),
            trailing: Text(
              '${_amount(accessoriesSummary?['transactionCount']).toInt()} transactions',
            ),
          ),
        ]),
      );
    }

    if (mixedEnabledModules.contains('mtush')) {
      sections.add(_buildSectionTitle('Mtush Performance'));
      if (sectionErrors.containsKey('mtush')) {
        sections.add(
          _buildReportCard('Mtush Report', [_buildDataError('mtush')]),
        );
      } else {
        sections.addAll([
          _buildMtushIncomeBreakdown(),
          _buildMtushProfitBreakdown(),
          _buildMtushPurchaseSummary(),
          _buildMtushExpenseBreakdown(),
          _buildMtushInstallmentSummary(),
          _buildMtushDailyTrend(),
          _buildSectionTitle(
            'Inventory',
            subtitle: 'Current Mtush stock snapshot',
          ),
          _buildMtushInventorySummary(),
        ]);
      }
    }

    if (mixedEnabledModules.contains('phone_repair')) {
      sections.add(_buildSectionTitle('Phone Repair Performance'));
      if (sectionErrors.containsKey('phone_repair')) {
        sections.add(
          _buildReportCard('Phone Repair Report', [
            _buildDataError('phone_repair'),
          ]),
        );
      } else {
        sections.addAll([
          _buildRepairOperations(),
          _buildRepairProfitBreakdown(),
          _buildRepairExpenses(),
          _buildRepairDailyTrend(),
        ]);
      }
    }

    if (mixedEnabledModules.contains('cybercafe')) {
      sections.add(_buildSectionTitle('Cyber Performance'));
      if (sectionErrors.containsKey('cybercafe')) {
        sections.add(
          _buildReportCard('Cyber Report', [_buildDataError('cybercafe')]),
        );
      } else {
        sections.addAll([
          _buildCyberIncomeBreakdown(),
          _buildCyberProfitBreakdown(),
          _buildCyberExpenses(),
          _buildCyberPaymentSummary(
            'paymentMethods',
            'Service Payments by Method',
          ),
          _buildCyberPaymentSummary('paymentStatuses', 'Payment Status'),
          _buildCyberTopServices(),
          _buildCyberDailyTrend(),
        ]);
      }
    }

    return sections;
  }

  Widget _buildMtushSummaryCards() {
    final revenue = _mtushAmount('revenue', 'total');
    final expenses = _mtushAmount('expenses', 'total');
    final netProfit = _mtushAmount('profit', 'net');
    final width = (MediaQuery.sizeOf(context).width - 32)
        .clamp(0.0, 1000.0)
        .toDouble();
    final columns = width >= 900
        ? 3
        : width >= 600
        ? 2
        : 1;
    final cardWidth = columns == 1
        ? width
        : (width - (columns - 1) * 12) / columns;

    return Wrap(
      spacing: 12,
      runSpacing: 4,
      children: [
        SizedBox(
          width: cardWidth,
          child: _buildMetricCard(
            title: 'Mtush Sales',
            value: _formatCurrency(revenue),
            icon: Icons.point_of_sale,
            color: const Color(0xFF1565C0),
          ),
        ),
        SizedBox(
          width: cardWidth,
          child: _buildMetricCard(
            title: 'Mtush Expenses',
            value: _formatCurrency(expenses),
            icon: Icons.money_off,
            color: Colors.deepOrange,
          ),
        ),
        SizedBox(
          width: cardWidth,
          child: _buildMetricCard(
            title: 'Net Profit',
            value: _formatCurrency(netProfit),
            icon: Icons.account_balance_wallet,
            color: const Color(0xFF2E7D32),
          ),
        ),
      ],
    );
  }

  Widget _buildRepairSummaryCards() {
    final charges = _repairAmount('jobs', 'repairCharges');
    final expenses = _repairAmount('expenses', 'total');
    final profit = _repairSection('profit')['net'];
    final netValue = profit is num ? _formatCurrency(profit) : 'Unavailable';
    final width = (MediaQuery.sizeOf(context).width - 32)
        .clamp(0.0, 1000.0)
        .toDouble();
    final columns = width >= 900
        ? 3
        : width >= 600
        ? 2
        : 1;
    final cardWidth = columns == 1
        ? width
        : (width - (columns - 1) * 12) / columns;

    return Wrap(
      spacing: 12,
      runSpacing: 4,
      children: [
        SizedBox(
          width: cardWidth,
          child: _buildMetricCard(
            title: 'Repair Charges',
            value: _formatCurrency(charges),
            icon: Icons.build_outlined,
            color: const Color(0xFF1565C0),
          ),
        ),
        SizedBox(
          width: cardWidth,
          child: _buildMetricCard(
            title: 'Phone Repair Expenses',
            value: _formatCurrency(expenses),
            icon: Icons.money_off,
            color: Colors.deepOrange,
          ),
        ),
        SizedBox(
          width: cardWidth,
          child: _buildMetricCard(
            title: 'Net Recorded Result',
            value: netValue,
            icon: Icons.account_balance_wallet,
            color: const Color(0xFF2E7D32),
          ),
        ),
      ],
    );
  }

  Widget _buildCyberSummaryCards() {
    final summary = _cyberSection('summary');
    final income = _amount(summary['income']);
    final expenses = _amount(summary['expenses']);
    final profit = _amount(summary['netProfit']);
    final transactions = _amount(summary['transactionCount']).toInt();
    final width = (MediaQuery.sizeOf(context).width - 32)
        .clamp(0.0, 1000.0)
        .toDouble();
    final columns = width >= 900
        ? 4
        : width >= 600
        ? 2
        : 1;
    final cardWidth = columns == 1
        ? width
        : (width - (columns - 1) * 12) / columns;

    return Wrap(
      spacing: 12,
      runSpacing: 4,
      children: [
        SizedBox(
          width: cardWidth,
          child: _buildMetricCard(
            title: 'Total Income',
            value: _formatCurrency(income),
            icon: Icons.trending_up,
            color: const Color(0xFF1565C0),
          ),
        ),
        SizedBox(
          width: cardWidth,
          child: _buildMetricCard(
            title: 'Expenses',
            value: _formatCurrency(expenses),
            icon: Icons.money_off,
            color: Colors.deepOrange,
          ),
        ),
        SizedBox(
          width: cardWidth,
          child: _buildMetricCard(
            title: 'Net Profit',
            value: _formatCurrency(profit),
            icon: Icons.account_balance_wallet,
            color: const Color(0xFF2E7D32),
          ),
        ),
        SizedBox(
          width: cardWidth,
          child: _buildMetricCard(
            title: 'Completed Transactions',
            value: '$transactions',
            icon: Icons.receipt_long,
            color: const Color(0xFF6A1B9A),
          ),
        ),
      ],
    );
  }

  Widget _buildBalanceNote() {
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 20),
      child: Text(
        widget.isMtush
            ? 'Net profit is Mtush sales and installment-order gross profit less Mtush expenses. Purchase costs are shown separately; sold stock cost is included in COGS. Installment payments are cash collections, not additional sales.'
            : widget.isPhoneRepair
            ? 'Repair payments shown are current amounts paid on jobs opened in this period, not payment events. Repair parts costs are not separately recorded, so the net recorded result is charges less expenses and may not include all repair costs.'
            : widget.isCyber
            ? 'Income is recorded money collected. Net profit uses service fees (excluding external pass-through fees), saved service entries, product gross profit and recorded expenses; other service costs are not separately recorded.'
            : widget.isMixed
            ? 'Module profit uses each enabled module’s recorded accounting data. Shared expenses are included once in the combined totals and are not assigned to a specific module.'
            : 'After expenses is an estimate; other operating costs may not be fully accounted for.',
        style: TextStyle(color: Colors.blueGrey.shade700, fontSize: 12),
      ),
    );
  }

  Widget _buildMtushFinancialRow(String title, num amount, {String? detail}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (detail != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    detail,
                    style: TextStyle(
                      color: Colors.blueGrey.shade700,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            _formatCurrency(amount),
            textAlign: TextAlign.end,
            style: const TextStyle(
              color: Color(0xFF1565C0),
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMtushIncomeBreakdown() {
    final installments = _mtushSection('installments');
    final payments = _mtushSection('installmentPayments');
    return _buildReportCard('Mtush Sales & Collections', [
      _buildMtushFinancialRow(
        'Product sales',
        _mtushAmount('revenue', 'productSales'),
        detail:
            '${_mtushCount('collected', 'productSalesCount')} paid product sales',
      ),
      _buildMtushFinancialRow(
        'Installment order value',
        _mtushAmount('revenue', 'installmentOrders'),
        detail:
            '${_amount(installments['count']).toInt()} active orders created in this period',
      ),
      _buildMtushFinancialRow(
        'Installment payments received',
        _amount(payments['total']),
        detail:
            '${_amount(payments['count']).toInt()} payments received in this period; not counted again as sales',
      ),
    ]);
  }

  Widget _buildMtushProfitBreakdown() {
    return _buildReportCard('Mtush Cost & Profit', [
      _buildMtushFinancialRow(
        'Product sales COGS',
        _mtushAmount('cogs', 'productSales'),
      ),
      _buildMtushFinancialRow(
        'Installment orders COGS',
        _mtushAmount('cogs', 'installmentOrders'),
      ),
      _buildMtushFinancialRow(
        'Total cost of goods sold',
        _mtushAmount('cogs', 'total'),
      ),
      _buildMtushFinancialRow('Gross profit', _mtushAmount('profit', 'total')),
      _buildMtushFinancialRow(
        'Mtush expenses',
        _mtushAmount('expenses', 'total'),
      ),
      _buildMtushFinancialRow('Net profit', _mtushAmount('profit', 'net')),
    ]);
  }

  Widget _buildMtushPurchaseSummary() {
    final purchases = _mtushSection('purchases');
    return _buildReportCard('Mtush Purchases & Stock Buying Costs', [
      _buildMtushFinancialRow(
        'Total purchase cost',
        _amount(purchases['totalCost']),
        detail:
            '${_amount(purchases['count']).toInt()} purchases; ${_amount(purchases['sellableUnits']).toInt()} sellable units received',
      ),
      _buildMtushFinancialRow('Bale purchases', _amount(purchases['baleCost'])),
      _buildMtushFinancialRow(
        'Individual purchases',
        _amount(purchases['individualCost']),
      ),
    ]);
  }

  Widget _buildMtushExpenseBreakdown() {
    final expenses = _mtushSection('expenses');
    final categories = expenses['byCategory'];
    final rows = categories is List
        ? categories.whereType<Map>().toList()
        : <Map>[];
    rows.sort(
      (left, right) =>
          _amount(right['amount']).compareTo(_amount(left['amount'])),
    );

    return _buildReportCard('Mtush Expenses by Category', [
      if (rows.isEmpty)
        const Text('No Mtush expenses for this period.')
      else
        for (final row in rows)
          _buildMtushFinancialRow(
            _formatLabel(row['category']?.toString() ?? 'other'),
            _amount(row['amount']),
            detail: '${_amount(row['count']).toInt()} expenses',
          ),
    ]);
  }

  Widget _buildMtushInstallmentSummary() {
    final installments = _mtushSection('installments');
    return _buildReportCard('Lipa Mdogo Mdogo', [
      _buildMtushFinancialRow(
        'Outstanding installment balance',
        _mtushAmount('outstanding', 'amount'),
        detail:
            '${_mtushCount('outstanding', 'orderCount')} pending or awaiting-collection orders (current balance)',
      ),
      _buildMtushFinancialRow(
        'Pending orders',
        _mtushAmount('pending', 'amount'),
        detail: '${_mtushCount('pending', 'count')} orders',
      ),
      _buildMtushFinancialRow(
        'Awaiting collection',
        _mtushAmount('awaitingCollection', 'amount'),
        detail: '${_mtushCount('awaitingCollection', 'count')} orders',
      ),
      _buildMtushFinancialRow(
        'Orders collected in this period',
        _mtushAmount('collectedOrders', 'amount'),
        detail:
            '${_mtushCount('collectedOrders', 'count')} orders; collection value is informational and not added again to sales',
      ),
      _buildMtushFinancialRow(
        'Order revenue recognized in this period',
        _amount(installments['revenue']),
        detail:
            '${_amount(installments['count']).toInt()} active orders by order date',
      ),
    ]);
  }

  Widget _buildMtushDailyTrend() {
    final values = mtushMetrics['daily'];
    final days = values is List ? values.whereType<Map>().toList() : <Map>[];
    return _buildReportCard('Sales & Profit by Day', [
      if (days.isEmpty)
        const Text('No daily data is available for this period.')
      else
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            columns: const [
              DataColumn(label: Text('Date')),
              DataColumn(label: Text('Sales'), numeric: true),
              DataColumn(label: Text('COGS'), numeric: true),
              DataColumn(label: Text('Expenses'), numeric: true),
              DataColumn(label: Text('Net profit'), numeric: true),
            ],
            rows: days.map((day) {
              final date = DateTime.tryParse(day['date']?.toString() ?? '')
                  ?.toLocal();
              return DataRow(
                cells: [
                  DataCell(Text(_formatDate(date))),
                  DataCell(Text(_formatCurrency(_amount(day['revenue'])))),
                  DataCell(Text(_formatCurrency(_amount(day['cogs'])))),
                  DataCell(Text(_formatCurrency(_amount(day['expenses'])))),
                  DataCell(
                    Text(
                      _formatCurrency(_amount(day['netProfit'])),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
    ]);
  }

  Widget _buildMtushInventorySummary() {
    final inventory = _mtushSection('inventory');
    final reserved = _mtushSection('reserved');
    final lowStock = _mtushSection('lowStock');
    final movements = _mtushSection('stockMovements');
    return _buildReportCard('Mtush Inventory & Stock Performance', [
      _buildSnapshotRow(
        'Products in stock',
        '${_mtushCount('inventory', 'productCount')}',
      ),
      _buildSnapshotRow(
        'Physical units',
        '${_mtushCount('inventory', 'physicalUnits')}',
      ),
      _buildSnapshotRow(
        'Available units',
        '${_mtushCount('inventory', 'availableUnits')}',
      ),
      _buildSnapshotRow(
        'Reserved units',
        '${_amount(reserved['units']).toInt()}',
      ),
      _buildSnapshotRow(
        'Current stock value at cost',
        _formatCurrency(_amount(inventory['value'])),
      ),
      _buildSnapshotRow(
        'Low-stock products',
        '${_amount(lowStock['count']).toInt()}',
      ),
      const Divider(height: 24),
      Text(
        '${_amount(movements['count']).toInt()} stock movements during this period',
        style: TextStyle(color: Colors.blueGrey.shade700, fontSize: 12),
      ),
      const SizedBox(height: 10),
      _buildSnapshotRow(
        'Stock received',
        '${_amount(movements['stockInUnits']).toInt()} units',
      ),
      _buildSnapshotRow(
        'Stock sold or removed',
        '${_amount(movements['stockOutUnits']).toInt()} units',
      ),
      _buildSnapshotRow(
        'Adjustment changes',
        '${_amount(movements['adjustmentUnits']).toInt()} net units',
      ),
    ]);
  }

  Widget _buildRepairFinancialRow(
    String title,
    String value, {
    String? detail,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (detail != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    detail,
                    style: TextStyle(
                      color: Colors.blueGrey.shade700,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(
              color: Color(0xFF1565C0),
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRepairOperations() {
    final jobs = _repairSection('jobs');
    final statuses = jobs['statusCounts'] is Map
        ? jobs['statusCounts'] as Map
        : const <String, dynamic>{};
    final pending =
        _amount(statuses['received']).toInt() +
        _amount(statuses['diagnosing']).toInt() +
        _amount(statuses['waiting_for_approval']).toInt() +
        _amount(statuses['waiting_for_parts']).toInt();
    return _buildReportCard('Repair Jobs and Collections', [
      _buildRepairFinancialRow(
        'Jobs registered in this period',
        '${_repairCount('jobs', 'count')}',
      ),
      _buildRepairFinancialRow(
        'Repair charges',
        _formatCurrency(_repairAmount('jobs', 'repairCharges')),
        detail: 'Final charges for jobs opened in this period',
      ),
      _buildRepairFinancialRow(
        'Final repair charges',
        _formatCurrency(_repairAmount('jobs', 'finalCharges')),
      ),
      _buildRepairFinancialRow(
        'Estimated charges',
        _formatCurrency(_repairAmount('jobs', 'estimatedCharges')),
      ),
      _buildRepairFinancialRow(
        'Paid to date on period jobs',
        _formatCurrency(_repairAmount('jobs', 'paidToDate')),
        detail:
            'Current cumulative amounts; not counted again as repair charges',
      ),
      _buildRepairFinancialRow(
        'Outstanding for period jobs',
        _formatCurrency(_repairAmount('jobs', 'outstanding')),
      ),
      _buildRepairFinancialRow(
        'Current outstanding balance',
        _formatCurrency(_repairAmount('jobs', 'currentOutstanding')),
        detail: 'All active Phone Repair jobs; current snapshot',
      ),
      const Divider(height: 20),
      _buildRepairFinancialRow('Pending', '$pending'),
      _buildRepairFinancialRow(
        'In progress',
        '${_amount(statuses['in_progress']).toInt()}',
      ),
      _buildRepairFinancialRow(
        'Completed, awaiting collection',
        '${_amount(statuses['completed']).toInt()}',
      ),
      _buildRepairFinancialRow(
        'Collected',
        '${_amount(statuses['collected']).toInt()}',
      ),
    ]);
  }

  Widget _buildRepairProfitBreakdown() {
    final profit = _repairSection('profit');
    final net = profit['net'];
    return _buildReportCard('Repair Charges and Recorded Result', [
      _buildRepairFinancialRow(
        'Final repair charges',
        _formatCurrency(_repairAmount('jobs', 'repairCharges')),
      ),
      _buildRepairFinancialRow(
        'Expenses',
        _formatCurrency(_repairAmount('expenses', 'total')),
      ),
      _buildRepairFinancialRow(
        'Net recorded result',
        net is num ? _formatCurrency(net) : 'Unavailable',
      ),
      const Text(
        'Parts used on repairs are not separately recorded, so this recorded '
        'result is repair charges less expenses and may not include all repair costs.',
        style: TextStyle(color: Colors.blueGrey, fontSize: 12),
      ),
    ]);
  }

  Widget _buildRepairExpenses() {
    final expenses = _repairSection('expenses');
    final values = expenses['byCategory'];
    final categories = values is List
        ? values.whereType<Map>().toList()
        : <Map>[];
    categories.sort(
      (left, right) =>
          _amount(right['amount']).compareTo(_amount(left['amount'])),
    );
    return _buildReportCard('Expenses by Category', [
      _buildRepairFinancialRow(
        'Total Phone Repair expenses',
        _formatCurrency(_repairAmount('expenses', 'total')),
      ),
      if (categories.isEmpty)
        const Text('No Phone Repair expenses for this period.')
      else
        for (final category in categories)
          _buildRepairFinancialRow(
            _formatLabel(category['category']?.toString() ?? 'other'),
            _formatCurrency(_amount(category['amount'])),
            detail: '${_amount(category['count']).toInt()} expenses',
          ),
    ]);
  }

  Widget _buildRepairDailyTrend() {
    final values = repairMetrics['daily'];
    final days = values is List ? values.whereType<Map>().toList() : <Map>[];
    return _buildReportCard('Repair Charges and Expenses by Day', [
      if (days.isEmpty)
        const Text('No daily data is available for this period.')
      else
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            columns: const [
              DataColumn(label: Text('Date')),
              DataColumn(label: Text('Repair charges'), numeric: true),
              DataColumn(label: Text('Expenses'), numeric: true),
              DataColumn(label: Text('Net recorded result'), numeric: true),
            ],
            rows: days.map((day) {
              final date = DateTime.tryParse(day['date']?.toString() ?? '')
                  ?.toLocal();
              final net = day['netRecorded'];
              return DataRow(
                cells: [
                  DataCell(Text(_formatDate(date))),
                  DataCell(
                    Text(_formatCurrency(_amount(day['repairCharges']))),
                  ),
                  DataCell(Text(_formatCurrency(_amount(day['expenses'])))),
                  DataCell(
                    Text(
                      _formatCurrency(_amount(net)),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
    ]);
  }

  Widget _buildCyberFinancialRow(String title, String value, {String? detail}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (detail != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    detail,
                    style: TextStyle(
                      color: Colors.blueGrey.shade700,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(
              color: Color(0xFF1565C0),
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCyberIncomeBreakdown() {
    final transactions = _cyberNestedSection('collections', 'transactions');
    final entries = _cyberNestedSection('collections', 'serviceEntries');
    return _buildReportCard('Cyber Income Sources', [
      _buildCyberFinancialRow(
        'Service transactions',
        _formatCurrency(_amount(transactions['collected'])),
        detail:
            '${_amount(transactions['count']).toInt()} paid transactions; '
            'includes ${_formatCurrency(_amount(transactions['externalFees']))} in external fees',
      ),
      _buildCyberFinancialRow(
        'Saved service entries',
        _formatCurrency(_amount(entries['revenue'])),
        detail:
            '${_amount(entries['count']).toInt()} entries without a payment-status field',
      ),
      _buildCyberFinancialRow(
        'Total income',
        _formatCurrency(_cyberAmount('summary', 'income')),
      ),
    ]);
  }

  Widget _buildCyberProfitBreakdown() {
    final transactions = _cyberNestedSection('collections', 'transactions');
    final entries = _cyberNestedSection('collections', 'serviceEntries');
    return _buildReportCard('Cyber Profit Summary', [
      _buildCyberFinancialRow(
        'Service transaction revenue',
        _formatCurrency(_amount(transactions['serviceRevenue'])),
        detail: 'External fees are excluded from business revenue.',
      ),
      _buildCyberFinancialRow(
        'Saved service entry revenue',
        _formatCurrency(_amount(entries['revenue'])),
      ),
      _buildCyberFinancialRow(
        'Recorded expenses',
        _formatCurrency(_cyberAmount('summary', 'expenses')),
      ),
      _buildCyberFinancialRow(
        'Net profit',
        _formatCurrency(_cyberAmount('summary', 'netProfit')),
      ),
    ]);
  }

  Widget _buildCyberExpenses() {
    final categoryValues = _cyberSection('expenseBreakdown')['byCategory'];
    final categories =
        (categoryValues is List
              ? categoryValues.whereType<Map>().toList()
              : <Map>[])
          ..sort(
            (left, right) =>
                _amount(right['amount']).compareTo(_amount(left['amount'])),
          );
    return _buildReportCard('Cyber Expenses by Category', [
      _buildCyberFinancialRow(
        'Total expenses',
        _formatCurrency(_cyberAmount('summary', 'expenses')),
      ),
      if (categories.isEmpty)
        const Text('No Cyber expenses for this period.')
      else
        for (final category in categories)
          _buildCyberFinancialRow(
            _formatLabel(category['name']?.toString() ?? 'other'),
            _formatCurrency(_amount(category['amount'])),
            detail: '${_amount(category['count']).toInt()} expenses',
          ),
    ]);
  }

  Widget _buildCyberPaymentSummary(String key, String title) {
    final rows = _cyberRows(key);
    return _buildReportCard(
      title,
      rows.isEmpty
          ? [const Text('No Cyber payments for this period.')]
          : rows
                .map(
                  (row) => _buildCyberFinancialRow(
                    _formatLabel(row['name']?.toString() ?? 'other'),
                    _formatCurrency(_amount(row['amount'])),
                    detail: '${_amount(row['count']).toInt()} records',
                  ),
                )
                .toList(),
    );
  }

  Widget _buildCyberTopServices() {
    final services = _cyberRows('topServices');
    return _buildReportCard(
      'Top Cyber Services',
      services.isEmpty
          ? [const Text('No Cyber service activity for this period.')]
          : services
                .take(5)
                .map(
                  (service) => _buildCyberFinancialRow(
                    service['name']?.toString() ?? 'Cyber service',
                    _formatCurrency(_amount(service['amount'])),
                    detail: '${_amount(service['count']).toInt()} records',
                  ),
                )
                .toList(),
    );
  }

  Widget _buildCyberDailyTrend() {
    final days = _cyberRows('daily');
    return _buildReportCard('Cyber Income and Profit by Day', [
      if (days.isEmpty)
        const Text('No daily data is available for this period.')
      else
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            columns: const [
              DataColumn(label: Text('Date')),
              DataColumn(label: Text('Income'), numeric: true),
              DataColumn(label: Text('Expenses'), numeric: true),
              DataColumn(label: Text('Net profit'), numeric: true),
              DataColumn(label: Text('Transactions'), numeric: true),
            ],
            rows: days.map((day) {
              final date = DateTime.tryParse(day['date']?.toString() ?? '')
                  ?.toLocal();
              return DataRow(
                cells: [
                  DataCell(Text(_formatDate(date))),
                  DataCell(Text(_formatCurrency(_amount(day['income'])))),
                  DataCell(Text(_formatCurrency(_amount(day['expenses'])))),
                  DataCell(
                    Text(
                      _formatCurrency(_amount(day['profit'])),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  DataCell(Text('${_amount(day['transactionCount']).toInt()}')),
                ],
              );
            }).toList(),
          ),
        ),
    ]);
  }

  String _formatLabel(String value) {
    return value
        .replaceAll('_', ' ')
        .split(' ')
        .map(
          (word) => word.isEmpty
              ? word
              : '${word[0].toUpperCase()}${word.substring(1)}',
        )
        .join(' ');
  }

  String _formatDate(DateTime? date) {
    if (date == null) return 'Date unavailable';
    return '${date.day}/${date.month}/${date.year}';
  }

  Widget _buildReportCard(String title, List<Widget> children) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFE3F2FD)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: Color(0xFF1565C0),
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const Divider(height: 24, color: Color(0xFFE3F2FD)),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _buildFinancialRow({
    required String title,
    required String section,
    required List<dynamic> records,
    required String amountField,
    String? countLabel,
    double? amountOverride,
  }) {
    if (sectionErrors.containsKey(section)) {
      return _buildDataError(section);
    }

    final detail = countLabel == null
        ? '${records.length} records'
        : '${records.length} $countLabel';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  detail,
                  style: TextStyle(
                    color: Colors.blueGrey.shade700,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            _formatCurrency(amountOverride ?? _sum(records, amountField)),
            textAlign: TextAlign.end,
            style: const TextStyle(
              color: Color(0xFF1565C0),
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIncomeBreakdown() {
    return _buildReportCard('Collection Sources', [
      _buildFinancialRow(
        title: 'Customer transactions',
        section: 'transactions',
        records: _paidTransactions,
        amountField: 'totalAmount',
        countLabel: 'paid',
      ),
      _buildFinancialRow(
        title: 'Product sales profit',
        section: 'product sales',
        records: _paidProductSales,
        amountField: 'profitAmount',
        countLabel: 'paid',
      ),
      _buildFinancialRow(
        title: 'Cyber services',
        section: 'cyber services',
        records: _filteredServiceEntries,
        amountField: 'totalPrice',
        countLabel: 'entries',
      ),
      _buildFinancialRow(
        title: 'Repair payments received',
        section: 'repairs',
        records: _filteredRepairJobs,
        amountField: 'amountPaid',
        countLabel: 'jobs',
      ),
    ]);
  }

  Map<String, double> _groupTotals(
    Iterable<dynamic> records,
    String labelField,
    String amountField, {
    String? fallbackField,
  }) {
    final totals = <String, double>{};
    for (final record in records) {
      if (record is! Map) continue;
      final fallback = fallbackField == null
          ? null
          : record[fallbackField]?.toString();
      final label = record[labelField]?.toString().trim();
      final name = label?.isNotEmpty == true
          ? label!
          : fallback?.isNotEmpty == true
          ? fallback!
          : 'Other';
      totals.update(
        name,
        (total) => total + _amount(record[amountField]),
        ifAbsent: () => _amount(record[amountField]),
      );
    }
    return totals;
  }

  Widget _buildRankedCard({
    required String title,
    required String section,
    required List<dynamic> records,
    required String labelField,
    required String amountField,
    String? fallbackField,
  }) {
    if (sectionErrors.containsKey(section)) {
      return _buildReportCard(title, [_buildDataError(section)]);
    }

    final totals =
        _groupTotals(
            records,
            labelField,
            amountField,
            fallbackField: fallbackField,
          ).entries.toList()
          ..sort((left, right) => right.value.compareTo(left.value));

    if (totals.isEmpty) {
      return _buildReportCard(title, [
        const Text('No records for this period.'),
      ]);
    }

    final topValue = totals.first.value;
    return _buildReportCard(
      title,
      totals.take(5).map((entry) {
        final progress = topValue == 0 ? 0.0 : entry.value / topValue;
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      entry.key,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _formatCurrency(entry.value),
                    style: const TextStyle(
                      color: Color(0xFF1565C0),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value: progress,
                color: const Color(0xFF1565C0),
                backgroundColor: const Color(0xFFE3F2FD),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildExpenseBreakdown() {
    if (sectionErrors.containsKey('expenses')) {
      return _buildReportCard('Expenses by Category', [
        _buildDataError('expenses'),
      ]);
    }

    final totals =
        _groupTotals(
            _filteredExpenses,
            'category',
            'amount',
            fallbackField: 'title',
          ).entries.toList()
          ..sort((left, right) => right.value.compareTo(left.value));

    if (totals.isEmpty) {
      return _buildReportCard('Expenses by Category', [
        const Text('No expenses for this period.'),
      ]);
    }

    final total = totals.fold<double>(0, (sum, entry) => sum + entry.value);
    return _buildReportCard(
      'Expenses by Category',
      totals.map((entry) {
        final share = total == 0 ? 0.0 : entry.value / total;
        final label = entry.key
            .replaceAll('_', ' ')
            .split(' ')
            .map(
              (word) => word.isEmpty
                  ? word
                  : '${word[0].toUpperCase()}${word.substring(1)}',
            )
            .join(' ');
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: Text(label)),
                  Text(
                    _formatCurrency(entry.value),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value: share,
                color: Colors.deepOrange,
                backgroundColor: const Color(0xFFFFE0B2),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildPaymentMethods() {
    if (sectionErrors.containsKey('transactions') ||
        sectionErrors.containsKey('product sales')) {
      return _buildReportCard('Sales by Payment Method', [
        if (sectionErrors.containsKey('transactions'))
          _buildDataError('transactions'),
        if (sectionErrors.containsKey('product sales'))
          _buildDataError('product sales'),
      ]);
    }

    final totals = <String, double>{};
    for (final record in [..._paidTransactions, ..._paidProductSales]) {
      if (record is! Map) continue;
      final method = record['paymentMethod']?.toString() ?? 'other';
      totals.update(
        method,
        (total) => total + _salesAmount(record),
        ifAbsent: () => _salesAmount(record),
      );
    }

    if (totals.isEmpty) {
      return _buildReportCard('Sales by Payment Method', [
        const Text('No paid sales for this period.'),
      ]);
    }

    final entries = totals.entries.toList()
      ..sort((left, right) => right.value.compareTo(left.value));
    return _buildReportCard(
      'Sales by Payment Method',
      entries.map((entry) {
        final method = entry.key
            .replaceAll('_', ' ')
            .split(' ')
            .map(
              (word) => word.isEmpty
                  ? word
                  : '${word[0].toUpperCase()}${word.substring(1)}',
            )
            .join(' ');
        return _buildFinancialRow(
          title: method,
          section: 'payment methods',
          records: [
            for (final record in [..._paidTransactions, ..._paidProductSales])
              if (record is Map &&
                  (record['paymentMethod']?.toString() ?? 'other') == entry.key)
                record,
          ],
          amountField: 'totalAmount',
          countLabel: 'paid',
          amountOverride: entry.value,
        );
      }).toList(),
    );
  }

  Widget _buildPaymentStatuses() {
    if (sectionErrors.containsKey('transactions') ||
        sectionErrors.containsKey('product sales')) {
      return _buildReportCard('Payment Status', [
        if (sectionErrors.containsKey('transactions'))
          _buildDataError('transactions'),
        if (sectionErrors.containsKey('product sales'))
          _buildDataError('product sales'),
      ]);
    }

    final counts = <String, int>{};
    final amounts = <String, double>{};
    for (final record in [
      ..._dateSelection.filterEntries(transactions),
      ..._dateSelection.filterEntries(productSales),
    ]) {
      if (record is! Map) continue;
      final status = record['paymentStatus']?.toString() ?? 'paid';
      counts.update(status, (count) => count + 1, ifAbsent: () => 1);
      amounts.update(
        status,
        (total) => total + _salesAmount(record),
        ifAbsent: () => _salesAmount(record),
      );
    }

    if (counts.isEmpty) {
      return _buildReportCard('Payment Status', [
        const Text('No customer transactions or product sales this period.'),
      ]);
    }

    final statuses = counts.keys.toList()
      ..sort((left, right) {
        const priority = {'paid': 0, 'pending': 1, 'cancelled': 2};
        return (priority[left] ?? 3).compareTo(priority[right] ?? 3);
      });
    return _buildReportCard(
      'Payment Status',
      statuses.map((status) {
        final label = status
            .replaceAll('_', ' ')
            .split(' ')
            .map(
              (word) => word.isEmpty
                  ? word
                  : '${word[0].toUpperCase()}${word.substring(1)}',
            )
            .join(' ');
        return _buildSnapshotRow(
          '$label (${counts[status]})',
          _formatCurrency(amounts[status] ?? 0),
        );
      }).toList(),
    );
  }

  Widget _buildRepairSummary() {
    if (sectionErrors.containsKey('repairs')) {
      return _buildReportCard('Repairs', [_buildDataError('repairs')]);
    }

    final statuses = <String, int>{};
    for (final job in _filteredRepairJobs) {
      if (job is! Map) continue;
      final status = job['status']?.toString() ?? 'received';
      statuses.update(status, (count) => count + 1, ifAbsent: () => 1);
    }

    if (statuses.isEmpty) {
      return _buildReportCard('Repairs', [
        const Text('No repair jobs for this period.'),
      ]);
    }

    final entries = statuses.entries.toList()
      ..sort((left, right) => right.value.compareTo(left.value));
    return _buildReportCard('Repairs', [
      _buildFinancialRow(
        title: 'Payments received',
        section: 'repairs',
        records: _filteredRepairJobs,
        amountField: 'amountPaid',
        countLabel: 'jobs',
      ),
      for (final entry in entries)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  entry.key
                      .replaceAll('_', ' ')
                      .split(' ')
                      .map(
                        (word) => word.isEmpty
                            ? word
                            : '${word[0].toUpperCase()}${word.substring(1)}',
                      )
                      .join(' '),
                ),
              ),
              Text('${entry.value}'),
            ],
          ),
        ),
    ]);
  }

  List<Map> get _activeInventoryItems => inventoryItems
      .whereType<Map>()
      .where((item) => item['isActive'] != false)
      .toList();

  Widget _buildInventorySummary() {
    if (sectionErrors.containsKey('inventory')) {
      return _buildReportCard('Current Inventory Snapshot', [
        _buildDataError('inventory'),
      ]);
    }

    final items = _activeInventoryItems;
    var stockUnits = 0;
    var lowStockCount = 0;
    var costValue = 0.0;
    var sellingValue = 0.0;
    for (final item in items) {
      final quantity = _amount(item['quantityInStock']);
      final reorderLevel = _amount(item['reorderLevel'] ?? 5);
      if (quantity <= reorderLevel) lowStockCount++;
      stockUnits += quantity.toInt();
      costValue += quantity * _amount(item['costPrice']);
      sellingValue += quantity * _amount(item['sellingPrice']);
    }

    return _buildReportCard('Current Inventory Snapshot', [
      Text(
        'Current stock levels; not affected by the selected report period.',
        style: TextStyle(color: Colors.blueGrey.shade700, fontSize: 12),
      ),
      const SizedBox(height: 12),
      _buildSnapshotRow('Active products', '${items.length}'),
      _buildSnapshotRow('Units in stock', '$stockUnits'),
      _buildSnapshotRow('At or below reorder level', '$lowStockCount'),
      _buildSnapshotRow('Stock value at cost', _formatCurrency(costValue)),
      _buildSnapshotRow('Potential sales value', _formatCurrency(sellingValue)),
    ]);
  }

  Widget _buildSnapshotRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(
            value,
            style: const TextStyle(
              color: Color(0xFF1565C0),
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              errorMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.red),
            ),
            const SizedBox(height: 12),
            ElevatedButton(onPressed: fetchReports, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        centerTitle: true,
        backgroundColor: const Color(0xFF1565C0),
        foregroundColor: Colors.white,
        title: const Text(
          'REPORTS',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : errorMessage != null
          ? _buildLoadError()
          : RefreshIndicator(
              onRefresh: () => fetchReports(refresh: true),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1000),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          DatePeriodFilterBar(
                            selection: _dateSelection,
                            onChanged: _onDateSelectionChanged,
                          ),
                          const SizedBox(height: 16),
                          if (!widget.isMtush &&
                              !widget.isPhoneRepair &&
                              !widget.isCyber &&
                              sectionErrors.isNotEmpty) ...[
                            _buildPartialDataNotice(),
                            const SizedBox(height: 8),
                          ],
                          _buildSectionTitle('Financial Overview'),
                          _buildSummaryCards(),
                          _buildBalanceNote(),
                          if (widget.isMixed) ...[
                            _buildSectionTitle('Enabled Module Performance'),
                            _buildMixedModuleBreakdown(),
                            ..._buildMixedModuleReports(),
                          ] else if (widget.isMtush) ...[
                            _buildMtushIncomeBreakdown(),
                            _buildMtushProfitBreakdown(),
                            _buildMtushPurchaseSummary(),
                            _buildMtushExpenseBreakdown(),
                            _buildMtushInstallmentSummary(),
                            _buildMtushDailyTrend(),
                            _buildSectionTitle(
                              'Inventory',
                              subtitle: 'Current Mtush stock snapshot',
                            ),
                            _buildMtushInventorySummary(),
                          ] else if (widget.isPhoneRepair) ...[
                            _buildSectionTitle('Phone Repair Performance'),
                            _buildRepairOperations(),
                            _buildRepairProfitBreakdown(),
                            _buildRepairExpenses(),
                            _buildRepairDailyTrend(),
                          ] else if (widget.isCyber) ...[
                            _buildSectionTitle('Cyber Performance'),
                            _buildCyberIncomeBreakdown(),
                            _buildCyberProfitBreakdown(),
                            _buildCyberExpenses(),
                            _buildCyberPaymentSummary(
                              'paymentMethods',
                              'Service Payments by Method',
                            ),
                            _buildCyberPaymentSummary(
                              'paymentStatuses',
                              'Payment Status',
                            ),
                            _buildCyberTopServices(),
                            _buildCyberDailyTrend(),
                          ] else ...[
                            _buildIncomeBreakdown(),
                            _buildExpenseBreakdown(),
                            _buildPaymentMethods(),
                            _buildPaymentStatuses(),
                            _buildRankedCard(
                              title: 'Top Product Sales by Profit',
                              section: 'product sales',
                              records: _paidProductSales,
                              labelField: 'productName',
                              amountField: 'profitAmount',
                              fallbackField: 'item',
                            ),
                            _buildRankedCard(
                              title: 'Top Cyber Services',
                              section: 'cyber services',
                              records: _filteredServiceEntries,
                              labelField: 'serviceName',
                              amountField: 'totalPrice',
                            ),
                            _buildRepairSummary(),
                            _buildSectionTitle(
                              'Inventory',
                              subtitle: 'Current stock snapshot',
                            ),
                            _buildInventorySummary(),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
