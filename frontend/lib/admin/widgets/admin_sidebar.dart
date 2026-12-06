import 'package:flutter/material.dart';

class AdminSidebar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onItemSelected;
  final VoidCallback onLogout;

  const AdminSidebar({
    super.key,
    required this.selectedIndex,
    required this.onItemSelected,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    const primaryBlue = Color(0xFF1565C0);
    const inkBlue = Color(0xFF17324D);
    const borderBlue = Color(0xFFD5E3F0);

    final items = [
      {'icon': Icons.dashboard, 'label': 'Dashboard', 'index': 0},
      {'icon': Icons.people, 'label': 'Users', 'index': 1},
      {'icon': Icons.store, 'label': 'Businesses', 'index': 2},
      {'icon': Icons.subscriptions, 'label': 'Subscriptions', 'index': 3},
      {'icon': Icons.payment, 'label': 'Payments', 'index': 4},
      {'icon': Icons.extension, 'label': 'Modules', 'index': 5},
      {'icon': Icons.history, 'label': 'Activity Logs', 'index': 6},
      {'icon': Icons.monitor_heart, 'label': 'Monitoring', 'index': 7},
      {'icon': Icons.settings, 'label': 'Settings', 'index': 8},
    ];

    return Container(
      width: 260,
      color: inkBlue,
      child: Column(
        children: [
          const SizedBox(height: 24),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Icon(
                  Icons.admin_panel_settings,
                  color: Color(0xFF42A5F5),
                  size: 28,
                ),
                SizedBox(width: 12),
                Text(
                  'TAURA ADMIN',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Expanded(
            child: ListView.builder(
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                final isSelected = selectedIndex == item['index'] as int;

                return Container(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? primaryBlue.withValues(alpha: 0.2)
                        : null,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: ListTile(
                      leading: Icon(
                        item['icon'] as IconData,
                        color: isSelected ? primaryBlue : Colors.white70,
                      ),
                      title: Text(
                        item['label'] as String,
                        style: TextStyle(
                          color: isSelected ? Colors.white : Colors.white70,
                          fontWeight: isSelected
                              ? FontWeight.w600
                              : FontWeight.normal,
                        ),
                      ),
                      selected: isSelected,
                      onTap: () => onItemSelected(item['index'] as int),
                    ),
                  ),
                );
              },
            ),
          ),
          const Divider(color: borderBlue),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Material(
              color: Colors.transparent,
              child: ListTile(
                leading: const Icon(Icons.logout, color: Colors.white70),
                title: const Text(
                  'Logout',
                  style: TextStyle(color: Colors.white70),
                ),
                onTap: onLogout,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
