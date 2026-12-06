import 'package:flutter/material.dart';

import '../providers/admin_provider_scope.dart';
import '../providers/admin_provider.dart';
import '../models/admin_payment.dart';

class AdminPaymentsScreen extends StatefulWidget {
  const AdminPaymentsScreen({super.key});

  @override
  State<AdminPaymentsScreen> createState() => _AdminPaymentsScreenState();
}

class _AdminPaymentsScreenState extends State<AdminPaymentsScreen> {
  String _statusFilter = '';
  String _search = '';
  int _page = 1;
  final int _limit = 20;
  bool _isRecording = false;
  final _recordFormKey = GlobalKey<FormState>();
  final _referenceController = TextEditingController();
  final _businessIdController = TextEditingController();
  final _userIdController = TextEditingController();
  final _amountController = TextEditingController();
  String _selectedMethod = 'cash';
  bool _didLoadPayments = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didLoadPayments) {
      _didLoadPayments = true;
      _loadPayments();
    }
  }

  Future<void> _loadPayments() async {
    final provider = AdminProviderScope.of(context);
    await provider.loadPayments(
      page: _page,
      limit: _limit,
      status: _statusFilter.isEmpty ? null : _statusFilter,
      search: _search.isEmpty ? null : _search,
    );
    if (mounted) setState(() {});
  }

  String _formatDate(dynamic value) {
    if (value == null) return '—';
    final date = DateTime.tryParse(value.toString());
    if (date == null) return '—';
    final local = date.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year} ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  String _money(double value) {
    return 'KES ${value.toStringAsFixed(2)}';
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'successful':
        return Colors.green;
      case 'pending':
        return Colors.orange;
      case 'failed':
        return Colors.red;
      case 'refunded':
        return Colors.grey;
      default:
        return Colors.grey;
    }
  }

  Future<void> _recordPayment() async {
    if (!_recordFormKey.currentState!.validate()) return;

    setState(() => _isRecording = true);

    try {
      final provider = AdminProviderScope.of(context);
      await provider.recordPayment({
        'reference': _referenceController.text.trim(),
        'businessId': _businessIdController.text.trim(),
        'userId': _userIdController.text.trim(),
        'amount': double.parse(_amountController.text.trim()),
        'paymentMethod': _selectedMethod,
        'status': 'pending',
      });
      if (mounted) Navigator.pop(context);
      await _loadPayments();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Payment recorded successfully')),
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() => _isRecording = false);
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
              provider.error ?? 'Unable to load payments.',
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
              Expanded(
                child: TextField(
                  decoration: InputDecoration(
                    hintText: 'Search by reference or business name',
                    prefixIcon: const Icon(
                      Icons.search,
                      color: Color(0xFF56738F),
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: Color(0xFFD5E3F0)),
                    ),
                  ),
                  onChanged: (value) {
                    setState(() => _search = value);
                    _page = 1;
                    _loadPayments();
                  },
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 140,
                child: DropdownButton<String>(
                  value: _statusFilter.isEmpty ? null : _statusFilter,
                  hint: const Text('All Status'),
                  items: const [
                    DropdownMenuItem(value: '', child: Text('All Status')),
                    DropdownMenuItem(
                      value: 'successful',
                      child: Text('Successful'),
                    ),
                    DropdownMenuItem(value: 'pending', child: Text('Pending')),
                    DropdownMenuItem(value: 'failed', child: Text('Failed')),
                    DropdownMenuItem(
                      value: 'refunded',
                      child: Text('Refunded'),
                    ),
                  ],
                  onChanged: (value) {
                    setState(() {
                      _statusFilter = value ?? '';
                      _page = 1;
                    });
                    _loadPayments();
                  },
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

  Widget _buildPaymentTable(
    List<AdminPayment> payments,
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
                  flex: 2,
                  child: Text(
                    'Reference',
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
                    'Business',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF17324D),
                      fontSize: 13,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    'Amount',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF17324D),
                      fontSize: 13,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    'Method',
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
                    'Date',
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
          if (payments.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Column(
                  children: [
                    const Icon(
                      Icons.receipt_long_outlined,
                      size: 48,
                      color: Color(0xFF90A4AE),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No payments found.',
                      style: TextStyle(color: Colors.grey[600], fontSize: 14),
                    ),
                  ],
                ),
              ),
            )
          else
            ...payments.map((p) => _buildPaymentRow(p, provider)),
        ],
      ),
    );
  }

  Widget _buildPaymentRow(AdminPayment payment, AdminProvider provider) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFEAF0F6))),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              payment.reference,
              style: const TextStyle(color: Color(0xFF17324D), fontSize: 13),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              payment.businessName ?? '—',
              style: const TextStyle(color: Color(0xFF56738F), fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              _money(payment.amount),
              style: const TextStyle(color: Color(0xFF17324D), fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              payment.paymentMethod.toUpperCase(),
              style: const TextStyle(color: Color(0xFF56738F), fontSize: 12),
            ),
          ),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: _statusColor(payment.status).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                payment.status.toUpperCase(),
                style: TextStyle(
                  color: _statusColor(payment.status),
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          Expanded(
            child: Text(
              _formatDate(payment.transactionDate),
              style: const TextStyle(color: Color(0xFF56738F), fontSize: 12),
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
                    _loadPayments();
                  }
                : null,
          ),
          Text(
            'Page $_page',
            style: const TextStyle(fontSize: 13, color: Color(0xFF56738F)),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: _page * _limit < provider.paymentTotal
                ? () {
                    setState(() => _page++);
                    _loadPayments();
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
    final payments = provider.payments;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FC),
      body: RefreshIndicator(
        onRefresh: _loadPayments,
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
                    'Payment Management',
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
                    onPressed: _isRecording ? null : _openRecordDialog,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Record Payment'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _buildSearchFilter(),
              const SizedBox(height: 24),
              if (provider.isLoading && payments.isEmpty)
                const Center(child: CircularProgressIndicator())
              else if (provider.error != null && payments.isEmpty)
                _errorPanel(provider, _loadPayments)
              else ...[
                _buildPaymentTable(payments, provider),
                const SizedBox(height: 16),
                _buildPagination(provider),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _openRecordDialog() {
    _referenceController.clear();
    _businessIdController.clear();
    _userIdController.clear();
    _amountController.clear();
    _selectedMethod = 'cash';
    _isRecording = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              title: const Text('Record Payment'),
              content: SizedBox(
                width: 400,
                child: SingleChildScrollView(
                  child: Form(
                    key: _recordFormKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextFormField(
                          controller: _referenceController,
                          decoration: const InputDecoration(
                            labelText: 'Payment Reference',
                            prefixIcon: Icon(Icons.receipt_outlined),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Reference is required';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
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
                          controller: _userIdController,
                          decoration: const InputDecoration(
                            labelText: 'User ID',
                            prefixIcon: Icon(Icons.person_outline),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'User ID is required';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _amountController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Amount (KES)',
                            prefixIcon: Icon(Icons.attach_money),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Amount is required';
                            }
                            if (double.tryParse(value) == null ||
                                double.parse(value) < 0) {
                              return 'Enter a valid amount';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        DropdownButtonFormField<String>(
                          decoration: const InputDecoration(
                            labelText: 'Payment Method',
                            prefixIcon: Icon(Icons.payment),
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'cash',
                              child: Text('Cash'),
                            ),
                            DropdownMenuItem(
                              value: 'mpesa',
                              child: Text('M-Pesa'),
                            ),
                            DropdownMenuItem(
                              value: 'bank',
                              child: Text('Bank Transfer'),
                            ),
                            DropdownMenuItem(
                              value: 'card',
                              child: Text('Card'),
                            ),
                            DropdownMenuItem(
                              value: 'other',
                              child: Text('Other'),
                            ),
                          ],
                          onChanged: (value) {
                            setDialogState(() => _selectedMethod = value!);
                          },
                          initialValue: _selectedMethod,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: _isRecording
                      ? null
                      : () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: _isRecording ? null : () => _recordPayment(),
                  child: const Text('Record'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  void dispose() {
    _referenceController.dispose();
    _businessIdController.dispose();
    _userIdController.dispose();
    _amountController.dispose();
    super.dispose();
  }
}
