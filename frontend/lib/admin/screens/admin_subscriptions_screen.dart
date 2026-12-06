import 'package:flutter/material.dart';

import '../providers/admin_provider_scope.dart';
import '../providers/admin_provider.dart';
import '../models/admin_subscription.dart';

class AdminSubscriptionsScreen extends StatefulWidget {
  const AdminSubscriptionsScreen({super.key});

  @override
  State<AdminSubscriptionsScreen> createState() =>
      _AdminSubscriptionsScreenState();
}

class _AdminSubscriptionsScreenState extends State<AdminSubscriptionsScreen> {
  String _statusFilter = '';
  int _page = 1;
  final int _limit = 20;
  bool _isAssigning = false;
  final _assignFormKey = GlobalKey<FormState>();
  final _businessIdController = TextEditingController();
  final _planIdController = TextEditingController();
  final _endDateController = TextEditingController();
  bool _didLoadSubscriptions = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didLoadSubscriptions) {
      _didLoadSubscriptions = true;
      _loadSubscriptions();
    }
  }

  Future<void> _loadSubscriptions() async {
    final provider = AdminProviderScope.of(context);
    await provider.loadSubscriptions(
      page: _page,
      limit: _limit,
      status: _statusFilter.isEmpty ? null : _statusFilter,
    );
    if (mounted) setState(() {});
  }

  String _formatDate(dynamic value) {
    if (value == null) return '—';
    final date = DateTime.tryParse(value.toString());
    if (date == null) return '—';
    final local = date.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}';
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'active':
        return Colors.green;
      case 'expired':
        return Colors.red;
      case 'cancelled':
        return Colors.grey;
      case 'suspended':
        return Colors.orange;
      case 'trial':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  Future<void> _assignSubscription() async {
    if (!_assignFormKey.currentState!.validate()) return;

    setState(() => _isAssigning = true);

    try {
      final provider = AdminProviderScope.of(context);
      await provider.assignSubscription({
        'businessId': _businessIdController.text.trim(),
        'planId': _planIdController.text.trim(),
        'endDate': _endDateController.text.trim(),
      });
      if (mounted) Navigator.pop(context);
      await _loadSubscriptions();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Subscription assigned successfully')),
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() => _isAssigning = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
    }
  }

  Future<void> _cancelSubscription(String subscriptionId) async {
    final provider = AdminProviderScope.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancel Subscription'),
        content: const Text(
          'Are you sure you want to cancel this subscription?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );

    if (!mounted || confirmed != true) return;

    try {
      await provider.cancelSubscription(subscriptionId);
      await _loadSubscriptions();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Subscription cancelled successfully')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
    }
  }

  Widget _errorPanel(AdminProvider provider, VoidCallback onRetry) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD5E3F0)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: Colors.red),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              provider.error ?? 'Unable to load subscriptions.',
              style: const TextStyle(color: Color(0xFF17324D), fontSize: 13),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }

  Widget _buildSearchFilter() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD5E3F0)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              SizedBox(
                width: 150,
                child: DropdownButton<String>(
                  value: _statusFilter.isEmpty ? null : _statusFilter,
                  hint: const Text('All Status'),
                  items: const [
                    DropdownMenuItem(value: '', child: Text('All Status')),
                    DropdownMenuItem(value: 'active', child: Text('Active')),
                    DropdownMenuItem(value: 'expired', child: Text('Expired')),
                    DropdownMenuItem(
                      value: 'cancelled',
                      child: Text('Cancelled'),
                    ),
                    DropdownMenuItem(
                      value: 'suspended',
                      child: Text('Suspended'),
                    ),
                    DropdownMenuItem(value: 'trial', child: Text('Trial')),
                  ],
                  onChanged: (value) {
                    setState(() {
                      _statusFilter = value ?? '';
                      _page = 1;
                    });
                    _loadSubscriptions();
                  },
                  isExpanded: true,
                  underline: const SizedBox(),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 150,
                child: DropdownButton<String>(
                  value: 'all',
                  hint: const Text('All Plans'),
                  items: const [
                    DropdownMenuItem(value: 'all', child: Text('All Plans')),
                  ],
                  onChanged: (_) {},
                  isExpanded: true,
                  underline: const SizedBox(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSubscriptionTable(
    List<AdminSubscription> subscriptions,
    AdminProvider provider,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD5E3F0)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFF4F7FC),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(12),
                topRight: Radius.circular(12),
              ),
            ),
            child: const Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(
                    'Business',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF17324D),
                      fontSize: 13,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'Plan',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF17324D),
                      fontSize: 13,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    'Status',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF17324D),
                      fontSize: 13,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    'Start Date',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF17324D),
                      fontSize: 13,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    'End Date',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF17324D),
                      fontSize: 13,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    'Actions',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF17324D),
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (subscriptions.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Column(
                  children: [
                    const Icon(
                      Icons.subscriptions,
                      size: 48,
                      color: Color(0xFF90A4AE),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No subscriptions found.',
                      style: TextStyle(color: Colors.grey[600], fontSize: 14),
                    ),
                  ],
                ),
              ),
            )
          else
            ...subscriptions.map((s) => _buildSubscriptionRow(s, provider)),
        ],
      ),
    );
  }

  Widget _buildSubscriptionRow(AdminSubscription sub, AdminProvider provider) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFEAF0F6))),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(
              sub.businessName,
              style: const TextStyle(color: Color(0xFF17324D), fontSize: 13),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              sub.planName,
              style: const TextStyle(color: Color(0xFF56738F), fontSize: 13),
            ),
          ),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: _statusColor(sub.status).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                sub.status.toUpperCase(),
                style: TextStyle(
                  color: _statusColor(sub.status),
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          Expanded(
            child: Text(
              _formatDate(sub.startDate),
              style: const TextStyle(color: Color(0xFF56738F), fontSize: 12),
            ),
          ),
          Expanded(
            child: Text(
              _formatDate(sub.endDate),
              style: const TextStyle(color: Color(0xFF56738F), fontSize: 12),
            ),
          ),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (sub.status == 'active')
                  IconButton(
                    icon: const Icon(Icons.cancel, color: Colors.red, size: 18),
                    onPressed: () => _cancelSubscription(sub.id),
                    tooltip: 'Cancel Subscription',
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPagination(AdminProvider provider) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            onPressed: _page > 1
                ? () {
                    setState(() => _page--);
                    _loadSubscriptions();
                  }
                : null,
          ),
          Text(
            'Page $_page',
            style: const TextStyle(fontSize: 13, color: Color(0xFF56738F)),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: _page * _limit < provider.subscriptionTotal
                ? () {
                    setState(() => _page++);
                    _loadSubscriptions();
                  }
                : null,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = AdminProviderScope.of(context);
    final subscriptions = provider.subscriptions;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FC),
      body: RefreshIndicator(
        onRefresh: _loadSubscriptions,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Subscription Management',
                    style: TextStyle(
                      color: Color(0xFF17324D),
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    onPressed: _isAssigning ? null : _openAssignDialog,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Assign Subscription'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _buildSearchFilter(),
              const SizedBox(height: 24),
              if (provider.isLoading && subscriptions.isEmpty)
                const Center(child: CircularProgressIndicator())
              else if (provider.error != null && subscriptions.isEmpty)
                _errorPanel(provider, _loadSubscriptions)
              else ...[
                _buildSubscriptionTable(subscriptions, provider),
                const SizedBox(height: 16),
                _buildPagination(provider),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _openAssignDialog() {
    _businessIdController.clear();
    _planIdController.clear();
    _endDateController.clear();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Assign Subscription'),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: Form(
              key: _assignFormKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: _businessIdController,
                    decoration: const InputDecoration(
                      labelText: 'Business ID',
                      prefixIcon: Icon(Icons.business_outlined),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Business ID is required';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _planIdController,
                    decoration: const InputDecoration(
                      labelText: 'Plan ID',
                      prefixIcon: Icon(Icons.card_membership_outlined),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Plan ID is required';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _endDateController,
                    decoration: const InputDecoration(
                      labelText: 'End Date (YYYY-MM-DD)',
                      prefixIcon: Icon(Icons.calendar_today),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'End date is required';
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => _assignSubscription(),
            child: const Text('Assign'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _businessIdController.dispose();
    _planIdController.dispose();
    _endDateController.dispose();
    super.dispose();
  }
}
