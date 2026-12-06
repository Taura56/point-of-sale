import 'package:flutter/material.dart';

import '../providers/admin_provider_scope.dart';
import '../providers/admin_provider.dart';
import '../models/admin_business.dart';

class AdminBusinessesScreen extends StatefulWidget {
  const AdminBusinessesScreen({super.key});

  @override
  State<AdminBusinessesScreen> createState() => _AdminBusinessesScreenState();
}

class _AdminBusinessesScreenState extends State<AdminBusinessesScreen> {
  final _searchController = TextEditingController();
  String _typeFilter = '';
  String _statusFilter = '';
  int _page = 1;
  final int _limit = 20;
  bool _didLoadBusinesses = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didLoadBusinesses) {
      _didLoadBusinesses = true;
      _loadBusinesses();
    }
  }

  Future<void> _loadBusinesses() async {
    final provider = AdminProviderScope.of(context);
    await provider.loadBusinesses(
      page: _page,
      limit: _limit,
      search: _searchController.text.isEmpty ? null : _searchController.text,
      businessType: _typeFilter.isEmpty ? null : _typeFilter,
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
      case 'suspended':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  Future<void> _suspendOrReactivateBusiness(AdminBusiness business) async {
    final provider = AdminProviderScope.of(context);
    final isSuspended = business.status == 'suspended';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(isSuspended ? 'Reactivate Business' : 'Suspend Business'),
        content: Text(
          isSuspended
              ? 'Are you sure you want to reactivate "${business.name}"?'
              : 'Are you sure you want to suspend "${business.name}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(isSuspended ? 'Reactivate' : 'Suspend'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      if (isSuspended) {
        await provider.reactivateBusiness(business.id);
      } else {
        await provider.suspendBusiness(business.id);
      }
      await _loadBusinesses();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Business ${isSuspended ? 'reactivated' : 'suspended'} successfully',
            ),
          ),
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

  Future<void> _editBusiness(AdminBusiness business) async {
    final provider = AdminProviderScope.of(context);
    final nameController = TextEditingController(text: business.name);
    final emailController = TextEditingController(text: business.email ?? '');
    final phoneController = TextEditingController(text: business.phone ?? '');
    final locationController = TextEditingController(
      text: business.location ?? '',
    );
    final formKey = GlobalKey<FormState>();
    var saving = false;
    var businessType = business.businessType;
    var enabledModules = business.enabledModules.isNotEmpty
        ? List<String>.from(business.enabledModules)
        : <String>['cybercafe', 'phone_repair'];
    const implementedModules = <Map<String, String>>[
      {'key': 'cybercafe', 'label': 'Cyber Café'},
      {'key': 'phone_repair', 'label': 'Phone Repair'},
      {'key': 'accessories_shop', 'label': 'Accessories Shop'},
      {'key': 'mtush', 'label': 'Mtush'},
    ];

    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: const Text('Edit Business'),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: nameController,
                        decoration: const InputDecoration(
                          labelText: 'Business name',
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? 'Business name is required'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: businessType,
                        decoration: const InputDecoration(
                          labelText: 'Business type',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'cybercafe',
                            child: Text('Cyber Café'),
                          ),
                          DropdownMenuItem(
                            value: 'phone_repair',
                            child: Text('Phone Repair'),
                          ),
                          DropdownMenuItem(
                            value: 'accessories_shop',
                            child: Text('Accessories Shop'),
                          ),
                          DropdownMenuItem(
                            enabled: false,
                            value: 'retail_shop',
                            child: Text('Retail Shop · Coming Soon'),
                          ),
                          DropdownMenuItem(
                            enabled: false,
                            value: 'kinyozi',
                            child: Text('Kinyozi · Coming Soon'),
                          ),
                          DropdownMenuItem(
                            value: 'mtush',
                            child: Text('Mtush'),
                          ),
                          DropdownMenuItem(
                            value: 'mixed',
                            child: Text('Mixed'),
                          ),
                          DropdownMenuItem(
                            enabled: false,
                            value: 'other',
                            child: Text('Other (legacy) · Coming Soon'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            setDialogState(() {
                              businessType = value;
                              if (value == 'mixed' &&
                                  enabledModules.toSet().length < 2) {
                                enabledModules = ['cybercafe', 'phone_repair'];
                              }
                            });
                          }
                        },
                      ),
                      if (businessType == 'mixed') ...[
                        const SizedBox(height: 8),
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Enabled modules (select at least two)',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        ...implementedModules.map((module) {
                          final key = module['key']!;
                          final selected = enabledModules.contains(key);
                          return CheckboxListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(module['label']!),
                            value: selected,
                            onChanged:
                                saving ||
                                    (selected && enabledModules.length <= 2)
                                ? null
                                : (checked) {
                                    setDialogState(() {
                                      if (checked == true) {
                                        enabledModules.add(key);
                                      } else if (enabledModules.length > 2) {
                                        enabledModules.remove(key);
                                      }
                                    });
                                  },
                          );
                        }),
                      ],
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Business email',
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return null;
                          }
                          return value.contains('@')
                              ? null
                              : 'Enter a valid email address';
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: phoneController,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(labelText: 'Phone'),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: locationController,
                        decoration: const InputDecoration(
                          labelText: 'Location',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        if (!formKey.currentState!.validate()) return;
                        setDialogState(() => saving = true);
                        try {
                          await provider.updateBusiness(business.id, {
                            'name': nameController.text.trim(),
                            'businessType': businessType,
                            if (businessType == 'mixed')
                              'enabledModules': enabledModules.toSet().toList(),
                            'email': emailController.text.trim(),
                            'phone': phoneController.text.trim(),
                            'location': locationController.text.trim(),
                          });
                          if (dialogContext.mounted) {
                            Navigator.pop(dialogContext);
                          }
                          await _loadBusinesses();
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Business updated successfully'),
                              ),
                            );
                          }
                        } catch (error) {
                          if (mounted) {
                            setDialogState(() => saving = false);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  error.toString().replaceFirst(
                                    'Exception: ',
                                    '',
                                  ),
                                ),
                              ),
                            );
                          }
                        }
                      },
                child: saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Save changes'),
              ),
            ],
          ),
        ),
      );
    } finally {
      nameController.dispose();
      emailController.dispose();
      phoneController.dispose();
      locationController.dispose();
    }
  }

  Future<void> _deleteBusiness(AdminBusiness business) async {
    final provider = AdminProviderScope.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete empty business?'),
        content: Text(
          'Permanently delete "${business.name}"? This is only allowed when '
          'the business has no users or operational records. Otherwise, suspend it instead.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;

    try {
      await provider.deleteBusiness(business.id, confirm: true);
      await _loadBusinesses();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Business deleted successfully')),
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
              provider.error ?? 'Unable to load businesses.',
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
      child: LayoutBuilder(
        builder: (context, constraints) {
          final search = TextField(
            controller: _searchController,
            decoration: const InputDecoration(
              hintText: 'Search businesses by name or email',
              prefixIcon: Icon(Icons.search, color: Color(0xFF56738F)),
            ),
            onChanged: (_) {
              _page = 1;
              _loadBusinesses();
            },
          );
          final typeFilter = DropdownButtonFormField<String>(
            initialValue: _typeFilter,
            decoration: const InputDecoration(labelText: 'Business type'),
            items: const [
              DropdownMenuItem(value: '', child: Text('All types')),
              DropdownMenuItem(value: 'cybercafe', child: Text('Cyber Café')),
              DropdownMenuItem(
                value: 'phone_repair',
                child: Text('Phone Repair'),
              ),
              DropdownMenuItem(
                value: 'accessories_shop',
                child: Text('Accessories'),
              ),
              DropdownMenuItem(
                value: 'retail_shop',
                child: Text('Retail Shop'),
              ),
              DropdownMenuItem(value: 'kinyozi', child: Text('Kinyozi')),
              DropdownMenuItem(value: 'mtush', child: Text('Mtush')),
              DropdownMenuItem(value: 'mixed', child: Text('Mixed')),
            ],
            onChanged: (value) {
              setState(() {
                _typeFilter = value ?? '';
                _page = 1;
              });
              _loadBusinesses();
            },
          );
          final statusFilter = DropdownButtonFormField<String>(
            initialValue: _statusFilter,
            decoration: const InputDecoration(labelText: 'Status'),
            items: const [
              DropdownMenuItem(value: '', child: Text('All statuses')),
              DropdownMenuItem(value: 'active', child: Text('Active')),
              DropdownMenuItem(value: 'suspended', child: Text('Suspended')),
            ],
            onChanged: (value) {
              setState(() {
                _statusFilter = value ?? '';
                _page = 1;
              });
              _loadBusinesses();
            },
          );
          if (constraints.maxWidth < 760) {
            return Column(
              children: [
                search,
                const SizedBox(height: 12),
                typeFilter,
                const SizedBox(height: 12),
                statusFilter,
              ],
            );
          }
          return Row(
            children: [
              Expanded(flex: 2, child: search),
              const SizedBox(width: 12),
              Expanded(child: typeFilter),
              const SizedBox(width: 12),
              Expanded(child: statusFilter),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBusinessTable(
    List<AdminBusiness> businesses,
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
                    'Business Name',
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
                    'Type',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF17324D),
                      fontSize: 13,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    'Owner',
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
                    'Registered',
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
          if (businesses.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Column(
                  children: [
                    const Icon(
                      Icons.store_outlined,
                      size: 48,
                      color: Color(0xFF90A4AE),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No businesses found.',
                      style: TextStyle(color: Colors.grey[600], fontSize: 14),
                    ),
                  ],
                ),
              ),
            )
          else
            ...businesses.map((b) => _buildBusinessRow(b, provider)),
        ],
      ),
    );
  }

  Widget _buildBusinessRow(AdminBusiness business, AdminProvider provider) {
    final isSuspended = business.status == 'suspended';
    final ownerName = business.owner?.fullName ?? 'No owner';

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
              business.name,
              style: const TextStyle(color: Color(0xFF17324D), fontSize: 13),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              business.businessType.toUpperCase(),
              style: const TextStyle(color: Color(0xFF56738F), fontSize: 12),
            ),
          ),
          Expanded(
            child: Text(
              ownerName,
              style: const TextStyle(color: Color(0xFF56738F), fontSize: 13),
            ),
          ),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: _statusColor(business.status).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                business.status.toUpperCase(),
                style: TextStyle(
                  color: _statusColor(business.status),
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          Expanded(
            child: Text(
              _formatDate(business.createdAt),
              style: const TextStyle(color: Color(0xFF56738F), fontSize: 12),
            ),
          ),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  icon: const Icon(
                    Icons.visibility,
                    color: Color(0xFF1565C0),
                    size: 18,
                  ),
                  onPressed: () => _viewBusinessDetails(business, provider),
                  tooltip: 'View Details',
                ),
                IconButton(
                  icon: const Icon(
                    Icons.edit_outlined,
                    color: Color(0xFF1565C0),
                    size: 18,
                  ),
                  onPressed: () => _editBusiness(business),
                  tooltip: 'Edit business',
                ),
                IconButton(
                  icon: Icon(
                    isSuspended ? Icons.restore : Icons.block,
                    color: isSuspended ? Colors.green : Colors.red,
                    size: 18,
                  ),
                  onPressed: () => _suspendOrReactivateBusiness(business),
                  tooltip: isSuspended ? 'Reactivate' : 'Suspend',
                ),
                IconButton(
                  icon: const Icon(
                    Icons.delete_outline,
                    color: Colors.red,
                    size: 18,
                  ),
                  onPressed: () => _deleteBusiness(business),
                  tooltip: 'Delete if empty',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _viewBusinessDetails(
    AdminBusiness business,
    AdminProvider provider,
  ) async {
    try {
      final details = await provider.getBusinessDetails(business.id);
      final data = details['data'];
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(data['name'] ?? 'Business Details'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _detailRow(
                  'Type',
                  data['businessType']?.toString().toUpperCase() ?? '—',
                ),
                _detailRow(
                  'Status',
                  data['status']?.toString().toUpperCase() ?? '—',
                ),
                _detailRow('Phone', data['phone'] ?? '—'),
                _detailRow('Email', data['email'] ?? '—'),
                _detailRow('Location', data['location'] ?? '—'),
                _detailRow(
                  'Owner',
                  data['owner'] != null
                      ? data['owner']['fullName'] ?? '—'
                      : '—',
                ),
                _detailRow(
                  'Owner Email',
                  data['owner'] != null ? data['owner']['email'] ?? '—' : '—',
                ),
                _detailRow('Registered', _formatDate(data['createdAt'])),
                const SizedBox(height: 16),
                const Text(
                  'Members',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF17324D),
                  ),
                ),
                const SizedBox(height: 8),
                if ((data['members'] as List?)?.isNotEmpty == true)
                  ...(data['members'] as List).map(
                    (m) => _detailRow(
                      '${m['fullName']} (${m['role']})',
                      '${m['email']} • ${m['status']}',
                    ),
                  )
                else
                  const Text(
                    'No members.',
                    style: TextStyle(color: Color(0xFF56738F), fontSize: 12),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
          ],
        ),
      );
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

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: const TextStyle(
                color: Color(0xFF56738F),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(color: Color(0xFF17324D), fontSize: 12),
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
                    _loadBusinesses();
                  }
                : null,
          ),
          Text(
            'Page $_page',
            style: const TextStyle(fontSize: 13, color: Color(0xFF56738F)),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: _page * _limit < provider.businessTotal
                ? () {
                    setState(() => _page++);
                    _loadBusinesses();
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
    final businesses = provider.businesses;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FC),
      body: RefreshIndicator(
        onRefresh: _loadBusinesses,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Business Management',
                style: TextStyle(
                  color: Color(0xFF17324D),
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              _buildSearchFilter(),
              const SizedBox(height: 24),
              if (provider.isLoading && businesses.isEmpty)
                const Center(child: CircularProgressIndicator())
              else if (provider.error != null && businesses.isEmpty)
                _errorPanel(provider, _loadBusinesses)
              else ...[
                LayoutBuilder(
                  builder: (context, constraints) {
                    final tableWidth = constraints.maxWidth < 1050
                        ? 1050.0
                        : constraints.maxWidth;
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: tableWidth,
                        child: _buildBusinessTable(businesses, provider),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 16),
                _buildPagination(provider),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
}
