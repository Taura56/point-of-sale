import 'package:flutter/material.dart';

import '../../screens/expenses_screen.dart';
import '../../screens/reports_screen.dart';
import '../screens/repair_jobs_screen.dart';

List<Widget> phoneRepairDrawerItems({required ValueChanged<Widget> onOpen}) {
  return [
    ListTile(
      leading: const Icon(Icons.build),
      title: const Text('Repair Jobs'),
      onTap: () => onOpen(const RepairJobsScreen()),
    ),
    ListTile(
      leading: const Icon(Icons.money_off),
      title: const Text('Expenses'),
      onTap: () => onOpen(const ExpensesScreen(isPhoneRepair: true)),
    ),
    ListTile(
      leading: const Icon(Icons.bar_chart),
      title: const Text('Reports'),
      onTap: () => onOpen(const ReportsScreen(isPhoneRepair: true)),
    ),
  ];
}
