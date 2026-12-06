import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../services/token_service.dart';
import '../../widgets/date_period_filter.dart';
import 'repair_details_screen.dart';

class RepairJobsScreen extends StatefulWidget {
  const RepairJobsScreen({super.key});

  @override
  State<RepairJobsScreen> createState() => _RepairJobsScreenState();
}

class _RepairJobsScreenState extends State<RepairJobsScreen> {
  static const _statuses = [
    'received',
    'diagnosing',
    'waiting_for_approval',
    'waiting_for_parts',
    'in_progress',
    'completed',
    'collected',
    'cancelled',
  ];

  List<dynamic> repairJobs = [];
  bool isLoading = true;
  bool isSaving = false;
  String? errorMessage;
  String _searchQuery = '';
  String _statusFilter = 'all';
  DatePeriodSelection _dateSelection = DatePeriodSelection(
    period: DatePeriod.day,
    anchorDate: DateTime.now(),
  );

  final customerNameController = TextEditingController();
  final customerPhoneController = TextEditingController();
  final deviceTypeController = TextEditingController();
  final brandController = TextEditingController();
  final modelController = TextEditingController();
  final repairNameController = TextEditingController();
  final reportedProblemController = TextEditingController();
  final priceController = TextEditingController();

  @override
  void initState() {
    super.initState();
    fetchRepairJobs();
  }

  @override
  void dispose() {
    customerNameController.dispose();
    customerPhoneController.dispose();
    deviceTypeController.dispose();
    brandController.dispose();
    modelController.dispose();
    repairNameController.dispose();
    reportedProblemController.dispose();
    priceController.dispose();
    super.dispose();
  }

  void showAddRepairDialog() {
    String? formError;

    showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Register Repair Job'),
          content: SizedBox(
            width: 560,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.68,
              ),
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    _formField(
                      customerNameController,
                      'Customer name',
                      isRequired: true,
                    ),
                    _formField(
                      customerPhoneController,
                      'Customer phone',
                      keyboardType: TextInputType.phone,
                      isRequired: true,
                    ),
                    _formField(
                      deviceTypeController,
                      'Device type (e.g. phone or tablet)',
                      isRequired: true,
                    ),
                    _formField(brandController, 'Brand', isRequired: true),
                    _formField(modelController, 'Model', isRequired: true),
                    _formField(
                      reportedProblemController,
                      'Reported fault',
                      maxLines: 2,
                      isRequired: true,
                    ),
                    _formField(repairNameController, 'Repair name (optional)'),
                    _formField(
                      priceController,
                      'Estimated cost (KSh)',
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      isRequired: true,
                    ),
                    if (formError != null) ...[
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          formError!,
                          style: TextStyle(color: Colors.red.shade700),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              onPressed: isSaving
                  ? null
                  : () => saveRepair(
                      dialogContext,
                      setDialogState,
                      (message) => setDialogState(() => formError = message),
                    ),
              icon: isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(isSaving ? 'Saving...' : 'Register Repair'),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      customerNameController.clear();
      customerPhoneController.clear();
      deviceTypeController.clear();
      brandController.clear();
      modelController.clear();
      repairNameController.clear();
      reportedProblemController.clear();
      priceController.clear();
    });
  }

  Widget _formField(
    TextEditingController controller,
    String label, {
    TextInputType? keyboardType,
    int maxLines = 1,
    bool isRequired = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        enabled: !isSaving,
        keyboardType: keyboardType,
        maxLines: maxLines,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText: isRequired ? '$label *' : label,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  Future<void> saveRepair(
    BuildContext dialogContext,
    StateSetter setDialogState,
    void Function(String?) setFormError,
  ) async {
    final price = double.tryParse(priceController.text.trim());
    final requiredValues = [
      customerNameController.text,
      customerPhoneController.text,
      deviceTypeController.text,
      brandController.text,
      modelController.text,
      reportedProblemController.text,
    ];
    if (requiredValues.any((value) => value.trim().isEmpty) ||
        price == null ||
        !price.isFinite ||
        price < 0) {
      setFormError(
        'Complete the customer and device details and enter a valid estimate.',
      );
      return;
    }

    setDialogState(() => isSaving = true);
    setFormError(null);
    try {
      final token = await TokenService.getToken();
      final businessId = await TokenService.getBusinessId();
      if (token == null || businessId == null) {
        throw Exception('Login information not found. Please log in again.');
      }

      await ApiService.post('/businesses/$businessId/repairs', {
        'repairName': repairNameController.text.trim(),
        'customerName': customerNameController.text.trim(),
        'customerPhone': customerPhoneController.text.trim(),
        'deviceType': deviceTypeController.text.trim(),
        'brand': brandController.text.trim(),
        'model': modelController.text.trim(),
        'reportedProblem': reportedProblemController.text.trim(),
        'estimatedCost': price,
      }, token: token);

      if (!mounted) return;
      if (dialogContext.mounted) Navigator.pop(dialogContext);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Repair job registered successfully.')),
      );
      await fetchRepairJobs();
    } catch (error) {
      if (!mounted) return;
      final message = error is ApiException
          ? error.message
          : error.toString().replaceFirst('Exception: ', '');
      if (dialogContext.mounted) {
        setFormError(message);
      } else {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) setState(() => isSaving = false);
      if (dialogContext.mounted) {
        setDialogState(() => isSaving = false);
      }
    }
  }

  Future<void> fetchRepairJobs() async {
    if (!mounted) return;
    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      final token = await TokenService.getToken();
      final businessId = await TokenService.getBusinessId();
      if (token == null || businessId == null) {
        throw Exception('Login information not found. Please log in again.');
      }
      final response = await ApiService.get(
        '/businesses/$businessId/repairs',
        token: token,
      );
      final values = response is Map ? response['data'] : null;
      if (values is! List) {
        throw Exception('Unable to load repair jobs.');
      }
      if (!mounted) return;
      setState(() {
        repairJobs = List<dynamic>.from(values);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        errorMessage = error is ApiException
            ? error.message
            : error.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  List<dynamic> get _visibleJobs {
    final query = _searchQuery.trim().toLowerCase();
    return _dateSelection.filterEntries(repairJobs).where((job) {
      if (job is! Map) return false;
      if (_statusFilter != 'all' && job['status'] != _statusFilter) {
        return false;
      }
      if (query.isEmpty) return true;
      final searchable = [
        job['repairName'],
        job['customerName'],
        job['customerPhone'],
        job['deviceType'],
        job['brand'],
        job['model'],
        job['reportedProblem'],
      ].join(' ').toLowerCase();
      return searchable.contains(query);
    }).toList();
  }

  double _charge(Map<dynamic, dynamic> job) {
    final finalCost = _amount(job['repairCost']);
    return finalCost > 0 ? finalCost : _amount(job['estimatedCost']);
  }

  double _amount(dynamic value) {
    final parsed = value is num
        ? value.toDouble()
        : double.tryParse(value?.toString() ?? '');
    return parsed != null && parsed.isFinite ? parsed : 0;
  }

  String _currency(num value) {
    final amount = value.toDouble();
    return 'KSh ${amount % 1 == 0 ? amount.toStringAsFixed(0) : amount.toStringAsFixed(2)}';
  }

  String _statusLabel(dynamic value) {
    final status = value?.toString() ?? 'received';
    return status
        .split('_')
        .map(
          (part) => part.isEmpty
              ? part
              : '${part[0].toUpperCase()}${part.substring(1)}',
        )
        .join(' ');
  }

  Color _statusColor(dynamic value) {
    switch (value) {
      case 'completed':
      case 'collected':
        return const Color(0xFF2E7D32);
      case 'in_progress':
      case 'diagnosing':
        return const Color(0xFF1565C0);
      case 'cancelled':
        return Colors.red.shade700;
      case 'waiting_for_parts':
      case 'waiting_for_approval':
        return Colors.deepOrange.shade700;
      default:
        return Colors.blueGrey.shade700;
    }
  }

  Future<void> _openJob(dynamic value) async {
    if (value is! Map) return;
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            RepairDetailsScreen(job: Map<String, dynamic>.from(value)),
      ),
    );
    if (result == true && mounted) await fetchRepairJobs();
  }

  Widget _buildStatusBadge(dynamic status) {
    final color = _statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        _statusLabel(status),
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildSummaryCard(
    String title,
    String value,
    IconData icon,
    Color color,
    double width,
  ) {
    return SizedBox(
      width: width,
      child: Card(
        elevation: 0,
        color: const Color(0xFFF7FAFD),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Color(0xFFDCE6EF)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: color.withValues(alpha: 0.1),
                child: Icon(icon, color: color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: Colors.blueGrey.shade700,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 17,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildJobCard(dynamic value) {
    if (value is! Map) return const SizedBox.shrink();
    final name = value['repairName']?.toString().trim();
    final device = [
      value['brand'],
      value['model'],
      value['deviceType'],
    ].where((part) => part?.toString().trim().isNotEmpty == true).join(' ');
    final title = name?.isNotEmpty == true
        ? name!
        : (value['reportedProblem']?.toString().trim().isNotEmpty == true
              ? value['reportedProblem'].toString()
              : device.isNotEmpty
              ? device
              : 'Repair job');
    final subtitle = [
      value['customerName'],
      value['customerPhone'],
      device,
    ].where((part) => part?.toString().trim().isNotEmpty == true).join(' • ');

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFE3F2FD)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: const CircleAvatar(
          backgroundColor: Color(0xFFE3F2FD),
          child: Icon(Icons.build_outlined, color: Color(0xFF1565C0)),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            subtitle.isEmpty ? 'Customer details unavailable' : subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              _currency(_charge(value)),
              style: const TextStyle(
                color: Color(0xFF1565C0),
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            _buildStatusBadge(value['status']),
          ],
        ),
        onTap: () => _openJob(value),
      ),
    );
  }

  Widget _buildJobTable(List<dynamic> jobs) {
    return Card(
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFE3F2FD)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          dataRowMinHeight: 60,
          dataRowMaxHeight: 72,
          columns: const [
            DataColumn(label: Text('Customer / Device')),
            DataColumn(label: Text('Reported fault')),
            DataColumn(label: Text('Charge'), numeric: true),
            DataColumn(label: Text('Status')),
          ],
          rows: jobs.whereType<Map>().map((job) {
            final device = [job['brand'], job['model'], job['deviceType']]
                .where((part) => part?.toString().trim().isNotEmpty == true)
                .join(' ');
            return DataRow(
              onSelectChanged: (_) => _openJob(job),
              cells: [
                DataCell(
                  SizedBox(
                    width: 220,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          job['customerName']?.toString() ?? 'Customer',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          device.isEmpty ? 'Device not specified' : device,
                          style: TextStyle(
                            color: Colors.blueGrey.shade700,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                DataCell(
                  SizedBox(
                    width: 220,
                    child: Text(
                      job['reportedProblem']?.toString() ?? '',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                DataCell(Text(_currency(_charge(job)))),
                DataCell(_buildStatusBadge(job['status'])),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visibleJobs = _visibleJobs;
    final periodCharges = visibleJobs.whereType<Map>().fold<double>(
      0,
      (total, job) => total + _charge(job),
    );
    final width = MediaQuery.sizeOf(context).width;
    final availableWidth = (width - 32).clamp(0.0, 1000.0).toDouble();
    final columns = availableWidth >= 900
        ? 4
        : availableWidth >= 620
        ? 2
        : 1;
    final cardWidth = columns == 1
        ? availableWidth
        : (availableWidth - (columns - 1) * 10) / columns;
    final activeCount = visibleJobs.where((job) {
      if (job is! Map) return false;
      return !['completed', 'collected', 'cancelled'].contains(job['status']);
    }).length;

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        backgroundColor: const Color(0xFF1565C0),
        foregroundColor: Colors.white,
        title: const Text(
          'REPAIR JOBS',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton.icon(
            onPressed: isSaving ? null : showAddRepairDialog,
            icon: const Icon(Icons.add),
            label: const Text('Register Repair Job'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF1565C0),
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(50),
            ),
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: fetchRepairJobs,
        child: LayoutBuilder(
          builder: (context, constraints) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1100),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DatePeriodFilterBar(
                        selection: _dateSelection,
                        onChanged: (selection) =>
                            setState(() => _dateSelection = selection),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 10,
                        runSpacing: 4,
                        children: [
                          _buildSummaryCard(
                            'Jobs in period',
                            isLoading ? '—' : '${visibleJobs.length}',
                            Icons.build_outlined,
                            const Color(0xFF1565C0),
                            cardWidth,
                          ),
                          _buildSummaryCard(
                            'Active jobs',
                            isLoading ? '—' : '$activeCount',
                            Icons.pending_actions_outlined,
                            Colors.deepOrange,
                            cardWidth,
                          ),
                          _buildSummaryCard(
                            'Charges / estimates',
                            isLoading ? '—' : _currency(periodCharges),
                            Icons.payments_outlined,
                            const Color(0xFF2E7D32),
                            cardWidth,
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      LayoutBuilder(
                        builder: (context, filterConstraints) {
                          final searchField = TextField(
                            onChanged: (value) =>
                                setState(() => _searchQuery = value),
                            decoration: const InputDecoration(
                              prefixIcon: Icon(Icons.search),
                              labelText: 'Search customer, device or fault',
                              border: OutlineInputBorder(),
                            ),
                          );
                          final statusField = DropdownButtonFormField<String>(
                            initialValue: _statusFilter,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Status',
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              const DropdownMenuItem(
                                value: 'all',
                                child: Text('All statuses'),
                              ),
                              ..._statuses.map(
                                (status) => DropdownMenuItem(
                                  value: status,
                                  child: Text(_statusLabel(status)),
                                ),
                              ),
                            ],
                            onChanged: (value) {
                              if (value != null) {
                                setState(() => _statusFilter = value);
                              }
                            },
                          );
                          if (filterConstraints.maxWidth >= 620) {
                            return Row(
                              children: [
                                Expanded(flex: 3, child: searchField),
                                const SizedBox(width: 12),
                                Expanded(child: statusField),
                              ],
                            );
                          }
                          return Column(
                            children: [
                              searchField,
                              const SizedBox(height: 12),
                              statusField,
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 16),
                      if (isLoading)
                        const Padding(
                          padding: EdgeInsets.all(32),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (errorMessage != null)
                        _buildErrorState()
                      else if (visibleJobs.isEmpty)
                        _buildEmptyState()
                      else if (constraints.maxWidth >= 760)
                        _buildJobTable(visibleJobs)
                      else
                        ...visibleJobs.map(_buildJobCard),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Text(
            errorMessage!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.red),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: fetchRepairJobs,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Card(
      elevation: 0,
      color: const Color(0xFFF7FAFD),
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          children: [
            const Icon(
              Icons.build_circle_outlined,
              size: 40,
              color: Color(0xFF7890A5),
            ),
            const SizedBox(height: 10),
            Text(
              _searchQuery.isEmpty && _statusFilter == 'all'
                  ? 'No repair jobs for this period.'
                  : 'No repair jobs match these filters.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}
