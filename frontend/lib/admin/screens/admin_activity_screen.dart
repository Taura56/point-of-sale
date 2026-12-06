import 'package:flutter/material.dart';

import '../providers/admin_provider_scope.dart';
import '../providers/admin_provider.dart';
import '../models/admin_audit_log.dart';

class AdminActivityScreen extends StatefulWidget {
  const AdminActivityScreen({super.key});

  @override
  State<AdminActivityScreen> createState() => _AdminActivityScreenState();
}

class _AdminActivityScreenState extends State<AdminActivityScreen> {
  final _searchController = TextEditingController();
  int _page = 1;
  final int _limit = 20;
  String? _actionFilter;
  String? _entityTypeFilter;
  bool _didLoadAuditLogs = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didLoadAuditLogs) {
      _didLoadAuditLogs = true;
      _loadAuditLogs();
    }
  }

  Future<void> _loadAuditLogs() async {
    final provider = AdminProviderScope.of(context);
    await provider.loadAuditLogs(
      page: _page,
      limit: _limit,
      action: _actionFilter,
      entityType: _entityTypeFilter,
      search: _searchController.text.trim().isEmpty
          ? null
          : _searchController.text.trim(),
    );
    if (mounted) setState(() {});
  }

  Widget _buildFilters() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD5E3F0)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final controls = [
            TextField(
              controller: _searchController,
              decoration: const InputDecoration(
                hintText: 'Search administrator, entity, description',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (_) {
                _page = 1;
                _loadAuditLogs();
              },
            ),
            DropdownButtonFormField<String>(
              initialValue: _actionFilter,
              decoration: const InputDecoration(labelText: 'Action'),
              items: const [
                DropdownMenuItem(value: null, child: Text('All actions')),
                DropdownMenuItem(value: 'admin.login', child: Text('Login')),
                DropdownMenuItem(value: 'admin.logout', child: Text('Logout')),
                DropdownMenuItem(
                  value: 'user.create',
                  child: Text('User created'),
                ),
                DropdownMenuItem(
                  value: 'user.update',
                  child: Text('User updated'),
                ),
                DropdownMenuItem(
                  value: 'user.delete',
                  child: Text('User deleted'),
                ),
                DropdownMenuItem(
                  value: 'user.role.update',
                  child: Text('Role changed'),
                ),
                DropdownMenuItem(
                  value: 'user.suspend',
                  child: Text('User suspended'),
                ),
                DropdownMenuItem(
                  value: 'user.reactivate',
                  child: Text('User reactivated'),
                ),
                DropdownMenuItem(
                  value: 'business.update',
                  child: Text('Business updated'),
                ),
                DropdownMenuItem(
                  value: 'business.delete',
                  child: Text('Business deleted'),
                ),
              ],
              onChanged: (value) {
                _actionFilter = value;
                _page = 1;
                _loadAuditLogs();
              },
            ),
            DropdownButtonFormField<String>(
              initialValue: _entityTypeFilter,
              decoration: const InputDecoration(labelText: 'Entity'),
              items: const [
                DropdownMenuItem(value: null, child: Text('All entities')),
                DropdownMenuItem(value: 'Admin', child: Text('Administrator')),
                DropdownMenuItem(value: 'User', child: Text('User')),
                DropdownMenuItem(value: 'Business', child: Text('Business')),
              ],
              onChanged: (value) {
                _entityTypeFilter = value;
                _page = 1;
                _loadAuditLogs();
              },
            ),
          ];
          if (constraints.maxWidth < 720) {
            return Column(
              children: [
                controls[0],
                const SizedBox(height: 12),
                controls[1],
                const SizedBox(height: 12),
                controls[2],
              ],
            );
          }
          return Row(
            children: [
              Expanded(flex: 2, child: controls[0]),
              const SizedBox(width: 12),
              Expanded(child: controls[1]),
              const SizedBox(width: 12),
              Expanded(child: controls[2]),
            ],
          );
        },
      ),
    );
  }

  String _formatDate(dynamic value) {
    if (value == null) return '—';
    final date = DateTime.tryParse(value.toString());
    if (date == null) return '—';
    final local = date.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year} ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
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
              provider.error ?? 'Unable to load activity logs.',
              style: const TextStyle(color: Color(0xFF17324D), fontSize: 13),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }

  Widget _buildAuditTable(List<AdminAuditLog> logs, AdminProvider provider) {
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
                    'Administrator',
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
                    'Action',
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
                    'Entity',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF17324D),
                      fontSize: 13,
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    'Description',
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
                    'IP Address',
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
          if (logs.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Column(
                  children: [
                    const Icon(
                      Icons.history,
                      size: 48,
                      color: Color(0xFF90A4AE),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No activity logs found.',
                      style: TextStyle(color: Colors.grey[600], fontSize: 14),
                    ),
                  ],
                ),
              ),
            )
          else
            ...logs.map((log) => _buildAuditRow(log, provider)),
        ],
      ),
    );
  }

  Widget _buildAuditRow(AdminAuditLog log, AdminProvider provider) {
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
              log.actorName,
              style: const TextStyle(color: Color(0xFF17324D), fontSize: 13),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              log.action,
              style: const TextStyle(color: Color(0xFF56738F), fontSize: 12),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              '${log.entityType}${log.entityName != null ? ' (${log.entityName})' : ''}',
              style: const TextStyle(color: Color(0xFF56738F), fontSize: 12),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              log.description,
              style: const TextStyle(color: Color(0xFF17324D), fontSize: 12),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              log.ipAddress ?? '—',
              style: const TextStyle(color: Color(0xFF56738F), fontSize: 12),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Expanded(
            child: Text(
              _formatDate(log.timestamp),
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
                    _loadAuditLogs();
                  }
                : null,
          ),
          Text(
            'Page $_page',
            style: const TextStyle(fontSize: 13, color: Color(0xFF56738F)),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: _page * _limit < provider.auditTotal
                ? () {
                    setState(() => _page++);
                    _loadAuditLogs();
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
    final logs = provider.auditLogs;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FC),
      body: RefreshIndicator(
        onRefresh: _loadAuditLogs,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Activity Logs',
                style: TextStyle(
                  color: Color(0xFF17324D),
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              _buildFilters(),
              const SizedBox(height: 16),
              if (provider.isLoading && logs.isEmpty)
                const Center(child: CircularProgressIndicator())
              else if (provider.error != null && logs.isEmpty)
                _errorPanel(provider, _loadAuditLogs)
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
                        child: _buildAuditTable(logs, provider),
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
