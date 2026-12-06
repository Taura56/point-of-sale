import 'package:flutter/material.dart';

import '../providers/admin_provider_scope.dart';

class AdminMonitoringScreen extends StatefulWidget {
  const AdminMonitoringScreen({super.key});

  @override
  State<AdminMonitoringScreen> createState() => _AdminMonitoringScreenState();
}

class _AdminMonitoringScreenState extends State<AdminMonitoringScreen> {
  bool _didLoadMonitoring = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didLoadMonitoring) {
      _didLoadMonitoring = true;
      _loadHealth();
    }
  }

  Future<void> _loadHealth() async {
    final provider = AdminProviderScope.of(context);
    await provider.loadMonitoring();
  }

  Widget _healthCard(
    String title,
    String value,
    Color color,
    IconData icon,
    String subtitle,
  ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD5E3F0)),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Color(0xFF56738F),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: TextStyle(
                    color: color,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Color(0xFF56738F),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(
                color: Color(0xFF56738F),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(color: Color(0xFF17324D), fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = AdminProviderScope.of(context);
    final health = provider.monitoringHealth;
    final database = health['database'] is Map
        ? Map<String, dynamic>.from(health['database'] as Map)
        : <String, dynamic>{};
    final backend = health['backend'] is Map
        ? Map<String, dynamic>.from(health['backend'] as Map)
        : <String, dynamic>{};
    final memory = health['memory'] is Map
        ? Map<String, dynamic>.from(health['memory'] as Map)
        : <String, dynamic>{};
    final stats = provider.monitoringStats;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FC),
      body: RefreshIndicator(
        onRefresh: _loadHealth,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Platform Monitoring',
                style: TextStyle(
                  color: Color(0xFF17324D),
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              if (provider.isLoading && health.isEmpty)
                const Center(child: CircularProgressIndicator())
              else if (provider.error != null && health.isEmpty)
                Center(
                  child: Column(
                    children: [
                      Text(provider.error!),
                      const SizedBox(height: 8),
                      OutlinedButton(
                        onPressed: _loadHealth,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              else ...[
                _healthCard(
                  'Database',
                  database['status']?.toString() ?? 'Unknown',
                  database['connected'] == true ? Colors.green : Colors.orange,
                  Icons.storage_outlined,
                  'MongoDB connection status',
                ),
                const SizedBox(height: 16),
                _healthCard(
                  'API Server',
                  backend['status']?.toString() ?? 'Unknown',
                  backend['status'] == 'running' ? Colors.green : Colors.orange,
                  Icons.router,
                  'Backend API process',
                ),
                const SizedBox(height: 16),
                _healthCard(
                  'Total Users',
                  '${stats['users'] ?? '—'}',
                  Colors.blue,
                  Icons.people,
                  'Registered platform users',
                ),
                const SizedBox(height: 16),
                _healthCard(
                  'Total Businesses',
                  '${stats['businesses'] ?? '—'}',
                  Colors.indigo,
                  Icons.store,
                  'Registered businesses',
                ),
                const SizedBox(height: 16),
                _healthCard(
                  'Total Payments',
                  '${stats['payments'] ?? '—'}',
                  Colors.orange,
                  Icons.payment,
                  'Payment records',
                ),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFD5E3F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'System Information',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF17324D),
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 16),
                      _infoRow(
                        'Environment',
                        backend['environment']?.toString() ?? 'Unknown',
                      ),
                      _infoRow('Uptime', '${backend['uptime'] ?? '—'} seconds'),
                      _infoRow(
                        'Memory used',
                        '${memory['heapUsed'] ?? '—'} MB of ${memory['heapTotal'] ?? '—'} MB',
                      ),
                      _infoRow(
                        'Subscriptions',
                        '${stats['subscriptions'] ?? '—'}',
                      ),
                      _infoRow(
                        'Last checked',
                        health['timestamp']?.toString() ?? '—',
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
