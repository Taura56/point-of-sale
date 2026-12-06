import 'package:flutter/material.dart';

import '../providers/admin_provider_scope.dart';
import '../providers/admin_provider.dart';

class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({super.key});

  static const Color inkBlue = Color(0xFF17324D);
  static const Color primaryBlue = Color(0xFF1565C0);
  static const Color muted = Color(0xFF56738F);
  static const Color borderColor = Color(0xFFD5E3F0);

  Map<String, dynamic> _map(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    return {};
  }

  String _value(dynamic value, [String fallback = '—']) {
    if (value == null || value.toString().trim().isEmpty) {
      return fallback;
    }
    return value.toString();
  }

  String _date(dynamic value) {
    if (value == null) return 'Date unavailable';

    final date = DateTime.tryParse(value.toString());
    if (date == null) return 'Date unavailable';

    final local = date.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/'
        '${local.year} ${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }

  String _money(double value) {
    final fixed = value.toStringAsFixed(2);
    final parts = fixed.split('.');
    final digits = parts[0];
    final buffer = StringBuffer();

    for (int i = 0; i < digits.length; i++) {
      buffer.write(digits[i]);
      final remaining = digits.length - i - 1;
      if (remaining > 0 && remaining % 3 == 0) {
        buffer.write(',');
      }
    }

    return 'KES ${buffer.toString()}.${parts[1]}';
  }

  @override
  Widget build(BuildContext context) {
    final provider = AdminProviderScope.of(context);
    final kpis = provider.kpis;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FC),
      body: RefreshIndicator(
        onRefresh: provider.loadDashboard,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _header(context, provider),
              const SizedBox(height: 24),

              if (provider.isLoading && kpis == null)
                const LinearProgressIndicator(),

              if (provider.error != null && kpis == null) _errorPanel(provider),

              if (kpis != null) ...[
                _sectionTitle(
                  'Platform Performance',
                  'Live overview of your platform',
                ),
                const SizedBox(height: 14),

                LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = constraints.maxWidth >= 1100
                        ? 4
                        : constraints.maxWidth >= 650
                        ? 2
                        : 1;

                    final cards = [
                      _kpiCard(
                        'Total Users',
                        '${kpis.totalUsers}',
                        Icons.people_alt_outlined,
                        primaryBlue,
                        'Registered platform users',
                      ),
                      _kpiCard(
                        'Active Businesses',
                        '${kpis.activeBusinesses}',
                        Icons.store_outlined,
                        Colors.teal,
                        '${kpis.totalBusinesses} total businesses',
                      ),
                      _kpiCard(
                        'Active Subscriptions',
                        '${kpis.activeSubscriptions}',
                        Icons.card_membership_outlined,
                        Colors.deepPurple,
                        '${kpis.totalSubscriptions} total subscriptions',
                      ),
                      _kpiCard(
                        'Total Revenue',
                        _money(kpis.totalRevenue),
                        Icons.account_balance_wallet_outlined,
                        Colors.orange.shade800,
                        '${kpis.successfulPayments} successful payments',
                      ),
                      _kpiCard(
                        'Active Users',
                        '${kpis.activeUsers}',
                        Icons.person_outline,
                        Colors.green,
                        '${kpis.suspendedUsers} suspended users',
                      ),
                      _kpiCard(
                        'Total Businesses',
                        '${kpis.totalBusinesses}',
                        Icons.business_outlined,
                        Colors.indigo,
                        '${kpis.suspendedBusinesses} suspended businesses',
                      ),
                      _kpiCard(
                        'Total Payments',
                        '${kpis.totalPayments}',
                        Icons.receipt_long_outlined,
                        Colors.blueGrey,
                        '${kpis.pendingPayments} pending payments',
                      ),
                      _kpiCard(
                        'Expired Subscriptions',
                        '${kpis.expiredSubscriptions}',
                        Icons.event_busy_outlined,
                        Colors.redAccent,
                        'Subscriptions requiring attention',
                      ),
                    ];

                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: cards.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                        mainAxisExtent: 135,
                      ),
                      itemBuilder: (_, index) => cards[index],
                    );
                  },
                ),

                const SizedBox(height: 28),
                _sectionTitle(
                  'Business Distribution',
                  'Businesses grouped by business type',
                ),
                const SizedBox(height: 14),
                _businessDistribution(provider),

                const SizedBox(height: 28),
                _sectionTitle(
                  'Platform Registrations',
                  'Recently registered users and businesses',
                ),
                const SizedBox(height: 14),

                LayoutBuilder(
                  builder: (context, constraints) {
                    if (constraints.maxWidth < 800) {
                      return Column(
                        children: [
                          _registrations(provider),
                          const SizedBox(height: 16),
                          _recentBusinesses(provider),
                        ],
                      );
                    }

                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _registrations(provider)),
                        const SizedBox(width: 16),
                        Expanded(child: _recentBusinesses(provider)),
                      ],
                    );
                  },
                ),

                const SizedBox(height: 28),
                _sectionTitle(
                  'Recent Activity',
                  'Latest administrative and platform events',
                ),
                const SizedBox(height: 14),
                _recentActivity(provider),
              ],

              if (provider.error != null && kpis != null) ...[
                const SizedBox(height: 16),
                _errorPanel(provider),
              ],

              const SizedBox(height: 24),
              Center(
                child: Text(
                  'TAURA ADMIN • Platform Administration',
                  style: TextStyle(
                    color: muted.withValues(alpha: 0.7),
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, AdminProvider provider) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 550;

        final heading = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Platform Overview',
              style: TextStyle(
                color: inkBlue,
                fontSize: 25,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'TAURA Platform Administrator Dashboard',
              style: TextStyle(color: muted, fontSize: 13),
            ),
          ],
        );

        final refresh = ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 200),
          child: OutlinedButton.icon(
            onPressed: provider.isLoading ? null : provider.loadDashboard,
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Refresh'),
          ),
        );

        if (compact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [heading, const SizedBox(height: 14), refresh],
          );
        }

        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [heading, refresh],
        );
      },
    );
  }

  Widget _sectionTitle(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: inkBlue,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(subtitle, style: const TextStyle(color: muted, fontSize: 12)),
      ],
    );
  }

  Widget _kpiCard(
    String title,
    String value,
    IconData icon,
    Color color,
    String description,
  ) {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.035),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 23),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: muted, fontSize: 12)),
                const SizedBox(height: 5),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: const TextStyle(
                      color: inkBlue,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: muted, fontSize: 10),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _panel({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: child,
    );
  }

  Widget _businessDistribution(AdminProvider provider) {
    final raw = provider.analytics['businessesByType'];
    final items = raw is List ? raw : [];

    if (items.isEmpty) {
      return _panel(child: _empty('No business distribution data available.'));
    }

    final rows = items.map((item) {
      if (item is Map) return Map<String, dynamic>.from(item);
      return <String, dynamic>{};
    }).toList();

    final maxCount = rows.fold<int>(0, (previous, item) {
      final count = (item['count'] as num?)?.toInt() ?? 0;
      return count > previous ? count : previous;
    });

    return _panel(
      child: Column(
        children: rows.map((item) {
          final type = _value(item['_id'], 'Unspecified');
          final count = (item['count'] as num?)?.toInt() ?? 0;
          final progress = maxCount == 0 ? 0.0 : count / maxCount;

          return Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      type.toUpperCase(),
                      style: const TextStyle(
                        color: inkBlue,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      '$count businesses',
                      style: const TextStyle(color: muted, fontSize: 12),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 9,
                    backgroundColor: const Color(0xFFEAF0F6),
                    valueColor: const AlwaysStoppedAnimation(primaryBlue),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _registrations(AdminProvider provider) {
    final records = provider.recentRegistrations;

    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Recent Users',
            style: TextStyle(
              color: inkBlue,
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 14),
          if (records.isEmpty)
            _empty('No recent registrations.')
          else
            ...records.map((record) {
              final user = _map(record);
              return _recordRow(
                icon: Icons.person_outline,
                title: _value(user['fullName']),
                subtitle: _value(user['email']),
                trailing: _value(user['status']),
                date: _date(user['createdAt']),
              );
            }),
        ],
      ),
    );
  }

  Widget _recentBusinesses(AdminProvider provider) {
    final records = provider.recentBusinesses;

    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Recent Businesses',
            style: TextStyle(
              color: inkBlue,
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 14),
          if (records.isEmpty)
            _empty('No recent businesses.')
          else
            ...records.map((record) {
              final business = _map(record);
              final owner = _map(business['owner']);

              return _recordRow(
                icon: Icons.store_outlined,
                title: _value(business['name']),
                subtitle:
                    '${_value(business['businessType'])} • '
                    '${_value(owner['fullName'], 'Owner unavailable')}',
                trailing: _value(business['status']),
                date: _date(business['createdAt']),
              );
            }),
        ],
      ),
    );
  }

  Widget _recentActivity(AdminProvider provider) {
    final records = provider.recentActivity;

    return _panel(
      child: records.isEmpty
          ? _empty('No recent platform activity.')
          : Column(
              children: records.map((record) {
                final activity = _map(record);

                return _recordRow(
                  icon: Icons.history,
                  title: _value(activity['action'], 'Platform activity'),
                  subtitle: _value(
                    activity['description'],
                    '${_value(activity['entityType'])} • '
                    '${_value(activity['entityName'])}',
                  ),
                  trailing: _value(activity['actorName']),
                  date: _date(activity['timestamp']),
                );
              }).toList(),
            ),
    );
  }

  Widget _recordRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required String trailing,
    required String date,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFEAF0F6))),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 17,
            backgroundColor: const Color(0xFFEAF2FC),
            child: Icon(icon, size: 17, color: primaryBlue),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: inkBlue,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: muted, fontSize: 11),
                ),
                const SizedBox(height: 4),
                Text(date, style: const TextStyle(color: muted, fontSize: 10)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 95),
            child: Text(
              trailing,
              maxLines: 2,
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: primaryBlue,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _empty(String message) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Center(
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: muted, fontSize: 12),
        ),
      ),
    );
  }

  Widget _errorPanel(AdminProvider provider) {
    return _panel(
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: Colors.red),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              provider.error ?? 'Unable to load dashboard data.',
              style: const TextStyle(color: inkBlue, fontSize: 12),
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 200),
            child: TextButton(
              onPressed: provider.loadDashboard,
              child: const Text('Retry'),
            ),
          ),
        ],
      ),
    );
  }
}
