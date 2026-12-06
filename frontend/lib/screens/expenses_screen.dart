import 'dart:async';

import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../services/token_service.dart';
import '../widgets/date_period_filter.dart';

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({
    super.key,
    this.isMtush = false,
    this.isPhoneRepair = false,
    this.isCyber = false,
    this.isMixed = false,
    this.enabledModules = const [],
  });

  final bool isMtush;
  final bool isPhoneRepair;
  final bool isCyber;
  final bool isMixed;
  final List<String> enabledModules;

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  static const List<String> _categories = [
    'rent',
    'electricity',
    'internet',
    'transport',
    'supplies',
    'maintenance',
    'salaries',
    'other',
  ];

  static const List<String> _paymentMethods = [
    'cash',
    'mpesa',
    'bank',
    'other',
  ];

  List<dynamic> expenses = [];
  final TextEditingController _searchController = TextEditingController();
  DatePeriodSelection _dateSelection = DatePeriodSelection(
    period: DatePeriod.month,
    anchorDate: DateTime.now(),
  );
  String _searchQuery = '';
  String _selectedCategory = 'all';
  bool _showAllDates = true;
  bool isLoading = true;
  bool isRefreshing = false;
  bool isPermissionDenied = false;
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    fetchExpenses();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<dynamic> get _filteredExpenses {
    final datedExpenses = _showAllDates
        ? expenses
        : _dateSelection.filterEntries(expenses, dateField: 'expenseDate');
    final query = _searchQuery.trim().toLowerCase();
    return datedExpenses.where((expense) {
      if (expense is! Map) return false;
      final category = expense['category']?.toString() ?? 'other';
      if (_selectedCategory != 'all' && category != _selectedCategory) {
        return false;
      }
      if (query.isEmpty) return true;
      return [
        expense['title'],
        expense['description'],
        category,
        expense['paymentMethod'],
      ].any((value) => value?.toString().toLowerCase().contains(query) == true);
    }).toList();
  }

  Future<void> fetchExpenses({bool refresh = false}) async {
    setState(() {
      if (refresh) {
        isRefreshing = true;
      } else {
        isLoading = true;
      }
      isPermissionDenied = false;
      errorMessage = null;
    });

    try {
      final token = await TokenService.getToken();
      final businessId = await TokenService.getBusinessId();

      if (token == null || businessId == null) {
        throw Exception('Login information not found. Please log in again.');
      }

      final response = await ApiService.get(
        '/businesses/$businessId/expenses',
        token: token,
      );
      final expenseList = response['expenses'];

      if (expenseList is! List) {
        throw Exception('Unable to load expenses.');
      }

      if (!mounted) return;

      setState(() {
        expenses = List<dynamic>.from(expenseList);
      });
    } catch (error) {
      if (!mounted) return;

      final forbidden =
          error is ApiException &&
          error.statusCode == 403 &&
          error.message == 'You do not have permission to perform this action';
      setState(() {
        isPermissionDenied = forbidden;
        errorMessage = forbidden
            ? 'Expense history is available only to owners and managers. '
                  'You may still add an expense if your role allows it.'
            : error.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
          isRefreshing = false;
        });
      }
    }
  }

  Future<void> showAddExpenseDialog() async {
    final formKey = GlobalKey<FormState>();
    final titleController = TextEditingController();
    final amountController = TextEditingController();
    final descriptionController = TextEditingController();

    String selectedCategory = 'other';
    String selectedPaymentMethod = 'cash';
    String selectedModule = 'shared';
    DateTime selectedDate = DateTime.now();
    bool isSubmitting = false;
    String? submissionError;
    Animation<double>? dialogAnimation;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        dialogAnimation = ModalRoute.of(dialogContext)?.animation;
        return StatefulBuilder(
          builder: (dialogContentContext, setDialogState) {
            Future<void> submitExpense() async {
              if (!formKey.currentState!.validate()) return;

              final amount = double.parse(amountController.text.trim());
              final request = <String, dynamic>{
                'title': titleController.text.trim(),
                'category': selectedCategory,
                'amount': amount,
                'paymentMethod': selectedPaymentMethod,
                'expenseDate': selectedDate.toIso8601String(),
                if (widget.isMixed && selectedModule != 'shared')
                  'module': selectedModule,
              };

              final description = descriptionController.text.trim();
              if (description.isNotEmpty) {
                request['description'] = description;
              }

              setDialogState(() {
                isSubmitting = true;
                submissionError = null;
              });

              try {
                final token = await TokenService.getToken();
                final businessId = await TokenService.getBusinessId();

                if (token == null || businessId == null) {
                  throw Exception(
                    'Login information not found. Please log in again.',
                  );
                }

                await ApiService.post(
                  '/businesses/$businessId/expenses',
                  request,
                  token: token,
                );

                if (!dialogContentContext.mounted) return;
                Navigator.pop(dialogContentContext);

                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Expense recorded successfully.'),
                  ),
                );
                await fetchExpenses(refresh: true);
              } catch (error) {
                if (!dialogContentContext.mounted) return;

                setDialogState(() {
                  submissionError = error.toString().replaceFirst(
                    'Exception: ',
                    '',
                  );
                });
              } finally {
                if (dialogContentContext.mounted) {
                  setDialogState(() {
                    isSubmitting = false;
                  });
                }
              }
            }

            return AlertDialog(
              title: const Text('Add Expense'),
              content: SizedBox(
                width: 520,
                child: SingleChildScrollView(
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          controller: titleController,
                          enabled: !isSubmitting,
                          decoration: const InputDecoration(
                            labelText: 'Expense Title',
                          ),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                              ? 'Enter an expense title.'
                              : null,
                          onChanged: (_) => setDialogState(() {
                            submissionError = null;
                          }),
                        ),
                        const SizedBox(height: 12),
                        if (widget.isMixed) ...[
                          DropdownButtonFormField<String>(
                            initialValue: selectedModule,
                            decoration: const InputDecoration(
                              labelText: 'Expense area',
                            ),
                            items: [
                              const DropdownMenuItem(
                                value: 'shared',
                                child: Text('Shared'),
                              ),
                              ...widget.enabledModules.map(
                                (module) => DropdownMenuItem(
                                  value: module,
                                  child: Text(_moduleLabel(module)),
                                ),
                              ),
                            ],
                            onChanged: isSubmitting
                                ? null
                                : (value) {
                                    if (value == null) return;
                                    setDialogState(() {
                                      selectedModule = value;
                                      submissionError = null;
                                    });
                                  },
                          ),
                          const SizedBox(height: 12),
                        ],
                        TextFormField(
                          controller: amountController,
                          enabled: !isSubmitting,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Amount (KSh)',
                          ),
                          validator: (value) {
                            final amount = double.tryParse(value?.trim() ?? '');
                            if (amount == null ||
                                !amount.isFinite ||
                                amount <= 0) {
                              return 'Enter an amount greater than zero.';
                            }
                            return null;
                          },
                          onChanged: (_) => setDialogState(() {
                            submissionError = null;
                          }),
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: selectedCategory,
                          decoration: const InputDecoration(
                            labelText: 'Category',
                          ),
                          items: _categories
                              .map(
                                (category) => DropdownMenuItem<String>(
                                  value: category,
                                  child: Text(_formatLabel(category)),
                                ),
                              )
                              .toList(),
                          onChanged: isSubmitting
                              ? null
                              : (value) {
                                  if (value == null) return;
                                  setDialogState(() {
                                    selectedCategory = value;
                                    submissionError = null;
                                  });
                                },
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: selectedPaymentMethod,
                          decoration: const InputDecoration(
                            labelText: 'Payment Method',
                          ),
                          items: _paymentMethods
                              .map(
                                (method) => DropdownMenuItem<String>(
                                  value: method,
                                  child: Text(_formatLabel(method)),
                                ),
                              )
                              .toList(),
                          onChanged: isSubmitting
                              ? null
                              : (value) {
                                  if (value == null) return;
                                  setDialogState(() {
                                    selectedPaymentMethod = value;
                                    submissionError = null;
                                  });
                                },
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: isSubmitting
                              ? null
                              : () async {
                                  final pickedDate = await showDatePicker(
                                    context: dialogContentContext,
                                    initialDate: selectedDate,
                                    firstDate: DateTime(2000),
                                    lastDate: DateTime(2100),
                                  );
                                  if (pickedDate == null) return;

                                  setDialogState(() {
                                    selectedDate = pickedDate;
                                    submissionError = null;
                                  });
                                },
                          icon: const Icon(Icons.calendar_today),
                          label: Text(
                            'Expense Date: ${_formatDate(selectedDate)}',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: descriptionController,
                          enabled: !isSubmitting,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            labelText: 'Description (Optional)',
                            alignLabelWithHint: true,
                          ),
                        ),
                        if (submissionError != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            submissionError!,
                            style: const TextStyle(color: Colors.red),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSubmitting
                      ? null
                      : () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: isSubmitting ? null : submitExpense,
                  child: isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Save Expense'),
                ),
              ],
            );
          },
        );
      },
    );

    await _waitForDialogDismissal(dialogAnimation);
    titleController.dispose();
    amountController.dispose();
    descriptionController.dispose();
  }

  Future<void> _waitForDialogDismissal(Animation<double>? animation) async {
    if (animation == null || animation.status == AnimationStatus.dismissed) {
      return;
    }

    final dismissed = Completer<void>();
    late final AnimationStatusListener listener;
    listener = (status) {
      if (status == AnimationStatus.dismissed) {
        animation.removeStatusListener(listener);
        dismissed.complete();
      }
    };
    animation.addStatusListener(listener);
    await dismissed.future;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isMtush) return _buildMtushPage();
    if (widget.isPhoneRepair) return _buildPhoneRepairPage();
    if (widget.isCyber) return _buildCyberPage();
    return _buildStandardPage();
  }

  Widget _buildStandardPage() {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isMixed ? 'Shared Expenses' : 'Expenses'),
        actions: [
          if (isRefreshing)
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            IconButton(
              tooltip: 'Refresh expenses',
              onPressed: isLoading ? null : () => fetchExpenses(refresh: true),
              icon: const Icon(Icons.refresh),
            ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : errorMessage != null
          ? _buildErrorState()
          : RefreshIndicator(
              onRefresh: () => fetchExpenses(refresh: true),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (widget.isMixed)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 12),
                          child: Text(
                            'Choose Shared or an enabled module when recording an expense.',
                            style: TextStyle(color: Colors.blueGrey),
                          ),
                        ),
                      Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: constraints.maxWidth >= 900 ? 1000 : 650,
                          ),
                          child: expenses.isEmpty
                              ? _buildEmptyState()
                              : Column(
                                  children: expenses
                                      .map(_buildExpenseCard)
                                      .toList(),
                                ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: isLoading ? null : showAddExpenseDialog,
        icon: const Icon(Icons.add),
        label: const Text('Add Expense'),
        backgroundColor: const Color(0xFF1565C0),
        foregroundColor: Colors.white,
      ),
    );
  }

  Widget _buildMtushPage() {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FC),
      appBar: AppBar(
        centerTitle: true,
        backgroundColor: const Color(0xFF1565C0),
        foregroundColor: Colors.white,
        title: const Text(
          'MTUSH EXPENSES',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        actions: [
          if (isRefreshing)
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2,
                ),
              ),
            )
          else
            IconButton(
              tooltip: 'Refresh expenses',
              onPressed: isLoading ? null : () => fetchExpenses(refresh: true),
              icon: const Icon(Icons.refresh),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : errorMessage != null
          ? _buildErrorState()
     : RefreshIndicator(
              onRefresh: () => fetchExpenses(refresh: true),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth >= 820;
                  final visibleExpenses = _filteredExpenses;
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(20),
                    children: [
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1120),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                runSpacing: 12,
                                spacing: 16,
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Review and track operating costs for this Mtush business.',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyLarge
                                            ?.copyWith(
                                              color: Colors.blueGrey.shade700,
                                            ),
                                      ),
                                    ],
                                  ),
                                  FilledButton.icon(
                                    onPressed: showAddExpenseDialog,
                                    icon: const Icon(Icons.add),
                                    label: const Text('Add Expense'),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 20),
                              _buildMtushExpenseSummary(visibleExpenses),
                              const SizedBox(height: 16),
                              _buildMtushExpenseFilters(isWide: isWide),
                              const SizedBox(height: 16),
                              if (visibleExpenses.isEmpty)
                                _buildMtushExpenseEmptyState()
                              else if (isWide)
                                _buildMtushExpenseTable(visibleExpenses)
                              else
                                ...visibleExpenses.map(_buildMtushExpenseCard),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
      floatingActionButton: isPermissionDenied
          ? FloatingActionButton.extended(
              onPressed: isLoading ? null : showAddExpenseDialog,
              icon: const Icon(Icons.add),
              label: const Text('Add Expense'),
              backgroundColor: const Color(0xFF1565C0),
              foregroundColor: Colors.white,
            )
          : null,
    );
  }

  Widget _buildPhoneRepairPage() {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FC),
      appBar: AppBar(
        centerTitle: true,
        backgroundColor: const Color(0xFF1565C0),
        foregroundColor: Colors.white,
        title: const Text(
          'PHONE REPAIR EXPENSES',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        actions: [
          if (isRefreshing)
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2,
                ),
              ),
            )
          else
            IconButton(
              tooltip: 'Refresh expenses',
              onPressed: isLoading ? null : () => fetchExpenses(refresh: true),
              icon: const Icon(Icons.refresh),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : errorMessage != null
          ? _buildErrorState()
          : RefreshIndicator(
              onRefresh: () => fetchExpenses(refresh: true),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth >= 820;
                  final visibleExpenses = _filteredExpenses;
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(20),
                    children: [
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1120),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                runSpacing: 12,
                                spacing: 16,
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Review and track operating costs for this repair business.',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyLarge
                                            ?.copyWith(
                                              color: Colors.blueGrey.shade700,
                                            ),
                                      ),
                                    ],
                                  ),
                                  FilledButton.icon(
                                    onPressed: showAddExpenseDialog,
                                    icon: const Icon(Icons.add),
                                    label: const Text('Add Expense'),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 20),
                              _buildMtushExpenseSummary(visibleExpenses),
                              const SizedBox(height: 16),
                              _buildMtushExpenseFilters(isWide: isWide),
                              const SizedBox(height: 16),
                              if (visibleExpenses.isEmpty)
                                _buildMtushExpenseEmptyState()
                              else if (isWide)
                                _buildMtushExpenseTable(visibleExpenses)
                              else
                                ...visibleExpenses.map(_buildMtushExpenseCard),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
      floatingActionButton: isPermissionDenied
          ? FloatingActionButton.extended(
              onPressed: isLoading ? null : showAddExpenseDialog,
              icon: const Icon(Icons.add),
              label: const Text('Add Expense'),
              backgroundColor: const Color(0xFF1565C0),
              foregroundColor: Colors.white,
            )
          : null,
    );
  }

  Widget _buildCyberPage() {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FC),
      appBar: AppBar(
        centerTitle: true,
        backgroundColor: const Color(0xFF1565C0),
        foregroundColor: Colors.white,
        title: const Text(
          'CYBER EXPENSES',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        actions: [
          if (isRefreshing)
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2,
                ),
              ),
            )
          else
            IconButton(
              tooltip: 'Refresh expenses',
              onPressed: isLoading ? null : () => fetchExpenses(refresh: true),
              icon: const Icon(Icons.refresh),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : errorMessage != null
          ? _buildErrorState()
          : RefreshIndicator(
              onRefresh: () => fetchExpenses(refresh: true),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth >= 820;
                  final visibleExpenses = _filteredExpenses;
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(20),
                    children: [
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1120),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                runSpacing: 12,
                                spacing: 16,
                                children: [
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 620,
                                    ),
                                    child: Text(
                                      'Review and track operating costs for this Cyber Café business.',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyLarge
                                          ?.copyWith(
                                            color: Colors.blueGrey.shade700,
                                          ),
                                    ),
                                  ),
                                  FilledButton.icon(
                                    onPressed: showAddExpenseDialog,
                                    icon: const Icon(Icons.add),
                                    label: const Text('Add Expense'),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 20),
                              _buildMtushExpenseSummary(visibleExpenses),
                              const SizedBox(height: 16),
                              _buildMtushExpenseFilters(isWide: isWide),
                              const SizedBox(height: 16),
                              if (visibleExpenses.isEmpty)
                                _buildMtushExpenseEmptyState()
                              else if (isWide)
                                _buildMtushExpenseTable(visibleExpenses)
                              else
                                ...visibleExpenses.map(_buildMtushExpenseCard),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
      floatingActionButton: isPermissionDenied
          ? FloatingActionButton.extended(
              onPressed: isLoading ? null : showAddExpenseDialog,
              icon: const Icon(Icons.add),
              label: const Text('Add Expense'),
              backgroundColor: const Color(0xFF1565C0),
              foregroundColor: Colors.white,
            )
          : null,
    );
  }

  Widget _buildMtushExpenseSummary(List<dynamic> visibleExpenses) {
    final total = visibleExpenses.fold<double>(
      0,
      (sum, expense) => sum + _expenseAmount(expense),
    );
    return Card(
      elevation: 1,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFDCE6EF)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            const CircleAvatar(
              backgroundColor: Color(0xFFE3F2FD),
              child: Icon(Icons.receipt_long, color: Color(0xFF1565C0)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Expenses in view',
                    style: TextStyle(
                      color: Color(0xFF56738F),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${visibleExpenses.length} ${visibleExpenses.length == 1 ? 'expense' : 'expenses'}',
                    style: const TextStyle(color: Color(0xFF607D8B)),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              _formatCurrency(total),
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: Color(0xFF1565C0),
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMtushExpenseFilters({required bool isWide}) {
    final searchField = TextField(
      controller: _searchController,
      onChanged: (value) => setState(() => _searchQuery = value),
      decoration: InputDecoration(
        labelText: 'Search expenses',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _searchQuery.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                onPressed: () {
                  _searchController.clear();
                  setState(() => _searchQuery = '');
                },
                icon: const Icon(Icons.clear),
              ),
      ),
    );
    final categoryField = DropdownButtonFormField<String>(
      initialValue: _selectedCategory,
      decoration: const InputDecoration(labelText: 'Category'),
      items: [
        const DropdownMenuItem(value: 'all', child: Text('All categories')),
        ..._categories.map(
          (category) => DropdownMenuItem(
            value: category,
            child: Text(_formatLabel(category)),
          ),
        ),
      ],
      onChanged: (value) {
        if (value != null) setState(() => _selectedCategory = value);
      },
    );

    return Card(
      elevation: 1,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFDCE6EF)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Find an expense',
              style: TextStyle(
                color: Color(0xFF17324D),
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            if (isWide)
              Row(
                children: [
                  Expanded(flex: 3, child: searchField),
                  const SizedBox(width: 12),
                  Expanded(flex: 2, child: categoryField),
                  const SizedBox(width: 12),
                  FilterChip(
                    label: const Text('All dates'),
                    selected: _showAllDates,
                    onSelected: (value) =>
                        setState(() => _showAllDates = value),
                  ),
                ],
              )
            else ...[
              searchField,
              const SizedBox(height: 12),
              categoryField,
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: FilterChip(
                  label: const Text('All dates'),
                  selected: _showAllDates,
                  onSelected: (value) => setState(() => _showAllDates = value),
                ),
              ),
            ],
            if (!_showAllDates) ...[
              const SizedBox(height: 12),
              DatePeriodFilterBar(
                selection: _dateSelection,
                onChanged: (selection) =>
                    setState(() => _dateSelection = selection),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMtushExpenseEmptyState() {
    final hasNoExpenses = expenses.isEmpty;
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          children: [
            const Icon(
              Icons.receipt_long_outlined,
              size: 40,
              color: Color(0xFF7890A5),
            ),
            const SizedBox(height: 10),
            Text(
              hasNoExpenses ? 'No expenses recorded yet.' : 'No matches found.',
              style: const TextStyle(
                color: Color(0xFF405A73),
                fontWeight: FontWeight.w600,
              ),
            ),
            if (hasNoExpenses) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: showAddExpenseDialog,
                icon: const Icon(Icons.add),
                label: const Text('Record an expense'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMtushExpenseTable(List<dynamic> visibleExpenses) {
    return Card(
      elevation: 1,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFDCE6EF)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: const [
            DataColumn(label: Text('Date')),
            DataColumn(label: Text('Expense')),
            DataColumn(label: Text('Category')),
            DataColumn(label: Text('Payment')),
            DataColumn(label: Text('Amount'), numeric: true),
          ],
          rows: visibleExpenses.map((expense) {
            final entry = expense as Map;
            final description = entry['description']?.toString().trim() ?? '';
            final recordedBy = entry['recordedBy'];
            final recordedByName = recordedBy is Map
                ? recordedBy['fullName']?.toString()
                : null;
            return DataRow(
              cells: [
                DataCell(Text(_formatDate(_expenseDate(entry)))),
                DataCell(
                  SizedBox(
                    width: 230,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry['title']?.toString() ?? 'Untitled Expense',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (description.isNotEmpty)
                          Text(
                            description,
                            style: TextStyle(
                              color: Colors.blueGrey.shade700,
                              fontSize: 12,
                            ),
                            overflow: TextOverflow.ellipsis,
                          )
                        else if (recordedByName != null)
                          Text(
                            'Recorded by $recordedByName',
                            style: TextStyle(
                              color: Colors.blueGrey.shade700,
                              fontSize: 12,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                ),
                DataCell(
                  Text(_formatLabel(entry['category']?.toString() ?? 'other')),
                ),
                DataCell(
                  Text(
                    _formatLabel(entry['paymentMethod']?.toString() ?? 'cash'),
                  ),
                ),
                DataCell(
                  Text(
                    _formatCurrency(entry['amount']),
                    style: const TextStyle(
                      color: Color(0xFF1565C0),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildMtushExpenseCard(dynamic expense) {
    if (expense is! Map) return const SizedBox.shrink();
    final description = expense['description']?.toString().trim() ?? '';
    final recordedBy = expense['recordedBy'];
    final recordedByName = recordedBy is Map
        ? recordedBy['fullName']?.toString()
        : null;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 1,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFDCE6EF)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const CircleAvatar(
                  backgroundColor: Color(0xFFE3F2FD),
                  child: Icon(Icons.receipt_long, color: Color(0xFF1565C0)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    expense['title']?.toString() ?? 'Untitled Expense',
                    style: const TextStyle(
                      color: Color(0xFF17324D),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _formatCurrency(expense['amount']),
                  style: const TextStyle(
                    color: Color(0xFF1565C0),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            if (description.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                description,
                style: TextStyle(color: Colors.blueGrey.shade700),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _expenseDetailChip(
                  Icons.category_outlined,
                  _formatLabel(expense['category']?.toString() ?? 'other'),
                ),
                _expenseDetailChip(
                  Icons.payments_outlined,
                  _formatLabel(expense['paymentMethod']?.toString() ?? 'cash'),
                ),
                _expenseDetailChip(
                  Icons.calendar_today_outlined,
                  _formatDate(_expenseDate(expense)),
                ),
                if (recordedByName != null)
                  _expenseDetailChip(Icons.person_outline, recordedByName),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _expenseDetailChip(IconData icon, String label) {
    return Chip(
      avatar: Icon(icon, size: 16, color: const Color(0xFF56738F)),
      label: Text(label),
      visualDensity: VisualDensity.compact,
      backgroundColor: const Color(0xFFF4F7FC),
      side: const BorderSide(color: Color(0xFFDCE6EF)),
    );
  }

  DateTime? _expenseDate(dynamic expense) {
    final dateValue = expense is Map ? expense['expenseDate'] : null;
    return dateValue == null
        ? null
        : DateTime.tryParse(dateValue.toString())?.toLocal();
  }

  double _expenseAmount(dynamic expense) {
    if (expense is! Map) return 0;
    final value = expense['amount'];
    final amount = value is num
        ? value.toDouble()
        : double.tryParse(value?.toString() ?? '');
    return amount != null && amount.isFinite ? amount : 0;
  }

  Widget _buildErrorState() {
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
            if (!isPermissionDenied)
              ElevatedButton(
                onPressed: fetchExpenses,
                child: const Text('Retry'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(16),
        child: SizedBox(
          width: double.infinity,
          child: Text(
            'No expenses recorded yet.',
            style: TextStyle(color: Colors.grey),
          ),
        ),
      ),
    );
  }

  Widget _buildExpenseCard(dynamic expense) {
    if (expense is! Map) return const SizedBox.shrink();

    final dateValue = expense['expenseDate'];
    final expenseDate = dateValue == null
        ? null
        : DateTime.tryParse(dateValue.toString())?.toLocal();
    final category = expense['category']?.toString() ?? 'other';
    final paymentMethod = expense['paymentMethod']?.toString();
    final description = expense['description']?.toString().trim() ?? '';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      child: ListTile(
        leading: const CircleAvatar(
          backgroundColor: Color(0xFFE3F2FD),
          child: Icon(Icons.receipt_long, color: Color(0xFF1565C0)),
        ),
        title: Text(
          expense['title']?.toString() ?? 'Untitled Expense',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            [
              if (description.isNotEmpty) description,
              if (widget.isMixed)
                'Area: ${expense['module'] == null ? 'Shared' : _moduleLabel(expense['module'].toString())}',
              'Category: ${_formatLabel(category)}',
              if (paymentMethod != null && paymentMethod.isNotEmpty)
                'Payment: ${_formatLabel(paymentMethod)}',
              _formatDate(expenseDate),
            ].join('\n'),
          ),
        ),
        trailing: Text(
          _formatCurrency(expense['amount']),
          textAlign: TextAlign.end,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Color(0xFF1565C0),
          ),
        ),
      ),
    );
  }

  String _formatCurrency(dynamic value) {
    final amount = value is num
        ? value.toDouble()
        : double.tryParse(value?.toString() ?? '');

    if (amount == null) return 'KSh —';

    final formattedAmount = amount % 1 == 0
        ? amount.toStringAsFixed(0)
        : amount.toStringAsFixed(2);
    return 'KSh $formattedAmount';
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

  String _moduleLabel(String module) => switch (module) {
    'cybercafe' => 'Cyber Café',
    'phone_repair' => 'Phone Repair',
    'mtush' => 'Mtush',
    _ => _formatLabel(module),
  };

  String _formatDate(DateTime? date) {
    if (date == null) return 'Date unavailable';

    return '${date.day}/${date.month}/${date.year} '
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
  }
}
