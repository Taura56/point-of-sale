import 'package:flutter/material.dart';

import '../providers/admin_provider_scope.dart';
import '../providers/admin_provider.dart';
import '../models/admin_user.dart';

class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

String _roleForBusiness(AdminUser user, String? businessId) {
  for (final membership in user.memberships) {
    if (membership.businessId == businessId) return membership.role;
  }
  return 'employee';
}

Widget _detailRow(String label, String value) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 110,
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

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final _searchController = TextEditingController();
  String _statusFilter = '';
  int _page = 1;
  final int _limit = 20;
  bool _isCreating = false;
  final _createFormKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  String? _selectedBusinessId;
  String? _selectedRole;
  bool _didLoadUsers = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didLoadUsers) {
      _didLoadUsers = true;
      _loadUsers();
    }
  }

  Future<void> _loadUsers() async {
    final provider = AdminProviderScope.of(context);
    await provider.loadUsers(
      page: _page,
      limit: _limit,
      search: _searchController.text.isEmpty ? null : _searchController.text,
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

  String _roleLabel(String role) {
    switch (role) {
      case 'owner':
        return 'Owner';
      case 'manager':
        return 'Manager';
      case 'employee':
        return 'Employee';
      default:
        return role.toUpperCase();
    }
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

  Future<void> _openCreateUserDialog() async {
    final provider = AdminProviderScope.of(context);
    await provider.loadBusinesses(limit: 100);
    if (!mounted) return;
    _nameController.clear();
    _emailController.clear();
    _phoneController.clear();
    _passwordController.clear();
    _selectedBusinessId = null;
    _selectedRole = null;
    _isCreating = false;
    _showCreateUserDialog();
  }

  void _showCreateUserDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              title: const Text('Create User Account'),
              content: SizedBox(
                width: 400,
                child: SingleChildScrollView(
                  child: Form(
                    key: _createFormKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextFormField(
                          controller: _nameController,
                          decoration: const InputDecoration(
                            labelText: 'Full Name',
                            prefixIcon: Icon(Icons.person_outline),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Full name is required';
                            }
                            if (value.trim().length < 2) {
                              return 'Full name must be at least 2 characters';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'Email Address',
                            prefixIcon: Icon(Icons.email_outlined),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Email is required';
                            }
                            if (!value.contains('@')) {
                              return 'Enter a valid email address';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'Phone Number',
                            prefixIcon: Icon(Icons.phone_outlined),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _passwordController,
                          obscureText: true,
                          decoration: const InputDecoration(
                            labelText: 'Password',
                            prefixIcon: Icon(Icons.lock_outline),
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Password is required';
                            }
                            if (value.length < 8) {
                              return 'Password must be at least 8 characters';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        DropdownButtonFormField<String>(
                          decoration: const InputDecoration(
                            labelText: 'Business Role (optional)',
                            prefixIcon: Icon(Icons.work_outline),
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'owner',
                              child: Text('Owner'),
                            ),
                            DropdownMenuItem(
                              value: 'manager',
                              child: Text('Manager'),
                            ),
                            DropdownMenuItem(
                              value: 'employee',
                              child: Text('Employee'),
                            ),
                          ],
                          onChanged: (value) {
                            setDialogState(() {
                              _selectedRole = value;
                            });
                          },
                          initialValue: _selectedRole,
                        ),
                        const SizedBox(height: 16),
                        DropdownButtonFormField<String>(
                          initialValue: _selectedBusinessId ?? '',
                          decoration: const InputDecoration(
                            labelText: 'Business (optional)',
                            prefixIcon: Icon(Icons.business_outlined),
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: '',
                              child: Text('No business membership'),
                            ),
                            ...AdminProviderScope.of(context).businesses.map(
                              (business) => DropdownMenuItem(
                                value: business.id,
                                child: Text(business.name),
                              ),
                            ),
                          ],
                          onChanged: (value) {
                            setDialogState(() {
                              _selectedBusinessId =
                                  value == null || value.isEmpty ? null : value;
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: _isCreating
                      ? null
                      : () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: _isCreating
                      ? null
                      : () => _createUser(dialogContext, setDialogState),
                  child: const Text('Create User'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _createUser(
    BuildContext dialogContext,
    StateSetter setDialogState,
  ) async {
    if (!_createFormKey.currentState!.validate()) return;
    if (_selectedBusinessId != null && _selectedRole == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Select a role for the selected business'),
        ),
      );
      return;
    }

    setDialogState(() => _isCreating = true);

    try {
      final provider = AdminProviderScope.of(context);
      final data = <String, dynamic>{
        'fullName': _nameController.text.trim(),
        'email': _emailController.text.trim(),
        'password': _passwordController.text,
      };
      if (_phoneController.text.trim().isNotEmpty) {
        data['phone'] = _phoneController.text.trim();
      }
      if (_selectedBusinessId != null && _selectedBusinessId!.isNotEmpty) {
        data['businessId'] = _selectedBusinessId!;
        data['role'] = _selectedRole!;
      }

      await provider.createUser(data);
      if (dialogContext.mounted) Navigator.pop(dialogContext);
      await _loadUsers();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('User account created successfully')),
        );
      }
    } catch (error) {
      if (mounted) {
        setDialogState(() => _isCreating = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
    }
  }

  Future<void> _suspendOrReactivateUser(AdminUser user) async {
    final provider = AdminProviderScope.of(context);
    final isSuspended = user.status == 'suspended';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(isSuspended ? 'Reactivate User' : 'Suspend User'),
        content: Text(
          isSuspended
              ? 'Are you sure you want to reactivate "${user.fullName}"?'
              : 'Are you sure you want to suspend "${user.fullName}"?',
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
        await provider.reactivateUser(user.id);
      } else {
        await provider.suspendUser(user.id);
      }
      await _loadUsers();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'User ${isSuspended ? 'reactivated' : 'suspended'} successfully',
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

  Future<void> _resetPassword(AdminUser user) async {
    final passwordController = TextEditingController();
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: const Text('Reset Password'),
            content: SizedBox(
              width: 300,
              child: TextField(
                controller: passwordController,
                obscureText: true,
                onChanged: (_) => setDialogState(() {}),
                decoration: const InputDecoration(
                  labelText: 'New Password',
                  prefixIcon: Icon(Icons.lock_outline),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: passwordController.text.length >= 8
                    ? () => Navigator.pop(dialogContext, true)
                    : null,
                child: const Text('Reset Password'),
              ),
            ],
          ),
        ),
      );

      if (!mounted || confirmed != true) return;

      final provider = AdminProviderScope.of(context);
      await provider.resetUserPassword(user.id, passwordController.text);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Password reset successfully')),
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
    } finally {
      passwordController.dispose();
    }
  }

  Future<void> _viewUserDetails(AdminUser user) async {
    if (!mounted) return;
    final provider = AdminProviderScope.of(context);
    try {
      final response = await provider.getUserDetails(user.id);
      final data = response['data'] as Map<String, dynamic>? ?? {};
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(data['fullName']?.toString() ?? user.fullName),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _detailRow('Email', data['email']?.toString() ?? user.email),
                  _detailRow('Phone', data['phone']?.toString() ?? '—'),
                  _detailRow(
                    'Status',
                    data['status']?.toString() ?? user.status,
                  ),
                  _detailRow('Registered', _formatDate(data['createdAt'])),
                  const SizedBox(height: 12),
                  const Text(
                    'Business memberships',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  ...((data['memberships'] as List?) ?? const []).map((item) {
                    final membership = item as Map;
                    return _detailRow(
                      membership['businessId']?.toString() ?? 'Business',
                      '${membership['role'] ?? '—'} • ${membership['status'] ?? '—'}',
                    );
                  }),
                  if (((data['memberships'] as List?) ?? const []).isEmpty)
                    const Text('No business memberships.'),
                  const SizedBox(height: 12),
                  const Text(
                    'Owned businesses',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  ...((data['ownedBusinesses'] as List?) ?? const []).map((
                    item,
                  ) {
                    final business = item as Map;
                    return _detailRow(
                      business['name']?.toString() ?? 'Business',
                      '${business['businessType'] ?? '—'} • ${business['status'] ?? '—'}',
                    );
                  }),
                  if (((data['ownedBusinesses'] as List?) ?? const []).isEmpty)
                    const Text('No owned businesses.'),
                ],
              ),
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

  Future<void> _manageUserRole(AdminUser user) async {
    final provider = AdminProviderScope.of(context);
    await provider.loadBusinesses(limit: 100);
    await provider.loadUsers(limit: 100);
    if (!mounted) return;
    if (provider.businesses.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Create a business before assigning a role.'),
        ),
      );
      return;
    }

    final membershipBusinessId = user.memberships.isNotEmpty
        ? user.memberships.first.businessId
        : null;
    String? selectedBusinessId =
        provider.businesses.any(
          (business) => business.id == membershipBusinessId,
        )
        ? membershipBusinessId
        : provider.businesses.first.id;
    String selectedRole = _roleForBusiness(user, selectedBusinessId);
    String? transferOwnerTo;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text('Manage ${user.fullName} roles'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue:
                      provider.businesses.any(
                        (business) => business.id == selectedBusinessId,
                      )
                      ? selectedBusinessId
                      : provider.businesses.first.id,
                  decoration: const InputDecoration(labelText: 'Business'),
                  items: provider.businesses
                      .map(
                        (business) => DropdownMenuItem(
                          value: business.id,
                          child: Text(business.name),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value == null) return;
                    setDialogState(() {
                      selectedBusinessId = value;
                      selectedRole = _roleForBusiness(user, value);
                      transferOwnerTo = null;
                    });
                  },
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: selectedRole,
                  decoration: const InputDecoration(labelText: 'Role'),
                  items: const [
                    DropdownMenuItem(value: 'owner', child: Text('Owner')),
                    DropdownMenuItem(value: 'manager', child: Text('Manager')),
                    DropdownMenuItem(
                      value: 'employee',
                      child: Text('Employee'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setDialogState(() => selectedRole = value);
                    }
                  },
                ),
                if (selectedRole != 'owner' &&
                    provider.businesses
                            .where(
                              (business) => business.id == selectedBusinessId,
                            )
                            .first
                            .owner
                            ?.id ==
                        user.id) ...[
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue: transferOwnerTo,
                    decoration: const InputDecoration(
                      labelText: 'Transfer current business owner',
                    ),
                    items: provider.users
                        .where(
                          (candidate) =>
                              candidate.id != user.id &&
                              candidate.status == 'active',
                        )
                        .map(
                          (candidate) => DropdownMenuItem(
                            value: candidate.id,
                            child: Text(candidate.fullName),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      setDialogState(() => transferOwnerTo = value);
                    },
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed:
                  selectedBusinessId == null ||
                      (selectedRole != 'owner' &&
                          provider.businesses
                                  .where(
                                    (business) =>
                                        business.id == selectedBusinessId,
                                  )
                                  .first
                                  .owner
                                  ?.id ==
                              user.id &&
                          transferOwnerTo == null)
                  ? null
                  : () => Navigator.pop(dialogContext, true),
              child: const Text('Save Role'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || selectedBusinessId == null) return;

    try {
      await provider.updateUserRole(
        user.id,
        businessId: selectedBusinessId!,
        role: selectedRole,
        transferOwnerTo: transferOwnerTo,
      );
      await _loadUsers();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Business role updated successfully')),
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

  Future<void> _deleteUser(AdminUser user) async {
    final provider = AdminProviderScope.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete User'),
        content: Text(
          'Are you sure you want to permanently delete "${user.fullName}"?\n\n'
          'This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (!mounted || confirmed != true) return;

    try {
      final details = await provider.getUserDetails(user.id);
      if (!mounted) return;
      final ownedBusinesses = details['data']?['ownedBusinesses'] ?? [];

      String? transferBusinessTo;
      if (ownedBusinesses is List && ownedBusinesses.isNotEmpty) {
        await provider.loadUsers(limit: 100);
        if (!mounted) return;
        final allUsers = provider.users
            .where(
              (candidate) =>
                  candidate.id != user.id && candidate.status == 'active',
            )
            .toList();
        if (allUsers.isEmpty) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Cannot delete user who owns businesses. No eligible users available to transfer ownership to.',
                ),
                backgroundColor: Colors.red,
              ),
            );
          }
          return;
        }

        transferBusinessTo = await showDialog<String?>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Transfer Business Ownership'),
            content: SizedBox(
              width: 350,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'This user owns business(es). Select a user to transfer ownership to:',
                    style: TextStyle(fontSize: 14),
                  ),
                  const SizedBox(height: 16),
                  ...allUsers.map(
                    (u) => ListTile(
                      title: Text(u.fullName),
                      subtitle: Text(u.email),
                      onTap: () => Navigator.pop(dialogContext, u.id),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, null),
                child: const Text('Cancel'),
              ),
            ],
          ),
        );

        if (transferBusinessTo == null) return;
      }

      await provider.deleteUser(
        user.id,
        confirm: true,
        transferBusinessTo: transferBusinessTo,
      );
      await _loadUsers();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('User account deleted successfully')),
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

  Future<void> _editUser(AdminUser user) async {
    final provider = AdminProviderScope.of(context);
    final nameController = TextEditingController(text: user.fullName);
    final emailController = TextEditingController(text: user.email);
    final phoneController = TextEditingController(text: user.phone ?? '');
    final formKey = GlobalKey<FormState>();
    var isSaving = false;

    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (dialogContext, setDialogState) {
              return AlertDialog(
                title: const Text('Edit User'),
                content: SizedBox(
                  width: 400,
                  child: SingleChildScrollView(
                    child: Form(
                      key: formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextFormField(
                            controller: nameController,
                            decoration: const InputDecoration(
                              labelText: 'Full Name',
                              prefixIcon: Icon(Icons.person_outline),
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Full name is required';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: emailController,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'Email Address',
                              prefixIcon: Icon(Icons.email_outlined),
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Email is required';
                              }
                              if (!value.contains('@')) {
                                return 'Enter a valid email address';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: phoneController,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'Phone Number',
                              prefixIcon: Icon(Icons.phone_outlined),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: isSaving
                        ? null
                        : () => Navigator.pop(dialogContext),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed: isSaving
                        ? null
                        : () async {
                            if (!formKey.currentState!.validate()) return;
                            setDialogState(() => isSaving = true);
                            try {
                              await provider.updateUser(user.id, {
                                'fullName': nameController.text.trim(),
                                'email': emailController.text.trim(),
                                'phone': phoneController.text.trim(),
                              });
                              if (dialogContext.mounted) {
                                Navigator.pop(dialogContext);
                              }
                              await _loadUsers();
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('User updated successfully'),
                                  ),
                                );
                              }
                            } catch (error) {
                              if (mounted) {
                                setDialogState(() => isSaving = false);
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
                    child: const Text('Save Changes'),
                  ),
                ],
              );
            },
          );
        },
      );
    } finally {
      nameController.dispose();
      emailController.dispose();
      phoneController.dispose();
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
              provider.error ?? 'Unable to load users.',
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
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search users by name, email, or phone',
                prefixIcon: const Icon(Icons.search, color: Color(0xFF56738F)),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Color(0xFFD5E3F0)),
                ),
              ),
              onChanged: (_) {
                _page = 1;
                _loadUsers();
              },
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 150,
            child: DropdownButton<String>(
              value: _statusFilter.isEmpty ? null : _statusFilter,
              hint: const Text('All Status'),
              items: const [
                DropdownMenuItem(value: '', child: Text('All Status')),
                DropdownMenuItem(value: 'active', child: Text('Active')),
                DropdownMenuItem(value: 'suspended', child: Text('Suspended')),
              ],
              onChanged: (value) {
                setState(() {
                  _statusFilter = value ?? '';
                  _page = 1;
                });
                _loadUsers();
              },
              isExpanded: true,
              underline: const SizedBox(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUserTable(List<AdminUser> users, AdminProvider provider) {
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
                    'Name',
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
                    'Email',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF17324D),
                      fontSize: 13,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    'Phone',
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
                    'Role',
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
          if (users.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Column(
                  children: [
                    const Icon(
                      Icons.people_outline,
                      size: 48,
                      color: Color(0xFF90A4AE),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No users found.',
                      style: TextStyle(color: Colors.grey[600], fontSize: 14),
                    ),
                  ],
                ),
              ),
            )
          else
            ...users.map((user) => _buildUserRow(user, provider)),
        ],
      ),
    );
  }

  Widget _buildUserRow(AdminUser user, AdminProvider provider) {
    final roles = user.memberships.map((m) => _roleLabel(m.role)).join(', ');
    final isSuspended = user.status == 'suspended';
    final isCurrentAdmin = user.id == provider.adminInfo?['id']?.toString();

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
              user.fullName,
              style: const TextStyle(color: Color(0xFF17324D), fontSize: 13),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              user.email,
              style: const TextStyle(color: Color(0xFF56738F), fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              user.phone ?? '—',
              style: const TextStyle(color: Color(0xFF56738F), fontSize: 13),
            ),
          ),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: _statusColor(user.status).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                user.status.toUpperCase(),
                style: TextStyle(
                  color: _statusColor(user.status),
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          Expanded(
            child: Text(
              roles.isEmpty ? '—' : roles,
              style: const TextStyle(color: Color(0xFF56738F), fontSize: 12),
            ),
          ),
          Expanded(
            child: Text(
              _formatDate(user.createdAt),
              style: const TextStyle(color: Color(0xFF56738F), fontSize: 12),
            ),
          ),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  icon: const Icon(
                    Icons.visibility_outlined,
                    color: Color(0xFF1565C0),
                    size: 18,
                  ),
                  onPressed: () => _viewUserDetails(user),
                  tooltip: 'View details',
                ),
                IconButton(
                  icon: const Icon(
                    Icons.admin_panel_settings_outlined,
                    color: Color(0xFF1565C0),
                    size: 18,
                  ),
                  onPressed: isCurrentAdmin
                      ? null
                      : () => _manageUserRole(user),
                  tooltip: 'Assign or change business role',
                ),
                IconButton(
                  icon: const Icon(
                    Icons.lock_reset,
                    color: Color(0xFF56738F),
                    size: 18,
                  ),
                  onPressed: isCurrentAdmin ? null : () => _resetPassword(user),
                  tooltip: 'Reset password',
                ),
                IconButton(
                  icon: const Icon(
                    Icons.edit,
                    color: Color(0xFF1565C0),
                    size: 18,
                  ),
                  onPressed: isCurrentAdmin ? null : () => _editUser(user),
                  tooltip: 'Edit',
                ),
                IconButton(
                  icon: Icon(
                    isSuspended ? Icons.restore : Icons.block,
                    color: isSuspended ? Colors.green : Colors.red,
                    size: 18,
                  ),
                  onPressed: isCurrentAdmin
                      ? null
                      : () => _suspendOrReactivateUser(user),
                  tooltip: isSuspended ? 'Reactivate' : 'Suspend',
                ),
                IconButton(
                  icon: const Icon(
                    Icons.delete_outline,
                    color: Colors.red,
                    size: 18,
                  ),
                  onPressed: isCurrentAdmin ? null : () => _deleteUser(user),
                  tooltip: 'Delete',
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
                    _loadUsers();
                  }
                : null,
          ),
          Text(
            'Page $_page',
            style: const TextStyle(fontSize: 13, color: Color(0xFF56738F)),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: _page * _limit < provider.userTotal
                ? () {
                    setState(() => _page++);
                    _loadUsers();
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
    final users = provider.users;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FC),
      body: RefreshIndicator(
        onRefresh: _loadUsers,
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
                    'User Management',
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
                    onPressed: _isCreating ? null : _openCreateUserDialog,
                    icon: const Icon(Icons.person_add, size: 18),
                    label: const Text('Create User'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _buildSearchFilter(),
              const SizedBox(height: 24),
              if (provider.isLoading && users.isEmpty)
                const Center(child: CircularProgressIndicator())
              else if (provider.error != null && users.isEmpty)
                _errorPanel(provider, _loadUsers)
              else ...[
                LayoutBuilder(
                  builder: (context, constraints) {
                    final tableWidth = constraints.maxWidth < 1150
                        ? 1150.0
                        : constraints.maxWidth;
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: tableWidth,
                        child: _buildUserTable(users, provider),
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
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }
}
