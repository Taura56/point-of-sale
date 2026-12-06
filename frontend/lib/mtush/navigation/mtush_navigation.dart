import 'package:flutter/material.dart';

/// Mtush navigation destinations. Independent of Cyber and Repair modules.
enum MtushDestination {
  dashboard,
  inventory,
  purchases,
  sales,
  installments,
  expenses,
  reports,
  settings,
}

class MtushNavigationItem {
  const MtushNavigationItem({
    required this.destination,
    required this.title,
    required this.icon,
  });

  final MtushDestination destination;
  final String title;
  final IconData icon;

  static List<MtushNavigationItem> get items => [
    const MtushNavigationItem(
      destination: MtushDestination.dashboard,
      title: 'Dashboard',
      icon: Icons.dashboard,
    ),
    const MtushNavigationItem(
      destination: MtushDestination.inventory,
      title: 'Stock & Inventory',
      icon: Icons.inventory_2_outlined,
    ),
    const MtushNavigationItem(
      destination: MtushDestination.purchases,
      title: 'Purchases',
      icon: Icons.shopping_cart_outlined,
    ),
    const MtushNavigationItem(
      destination: MtushDestination.sales,
      title: 'Product Sales',
      icon: Icons.point_of_sale,
    ),
    const MtushNavigationItem(
      destination: MtushDestination.installments,
      title: 'Lipa Mdogo',
      icon: Icons.add_card,
    ),
    const MtushNavigationItem(
      destination: MtushDestination.expenses,
      title: 'Expenses',
      icon: Icons.receipt_long_outlined,
    ),
    const MtushNavigationItem(
      destination: MtushDestination.reports,
      title: 'Reports',
      icon: Icons.bar_chart,
    ),
    const MtushNavigationItem(
      destination: MtushDestination.settings,
      title: 'Settings',
      icon: Icons.settings_outlined,
    ),
  ];

  static MtushNavigationItem? byDestination(MtushDestination destination) {
    try {
      return items.firstWhere((item) => item.destination == destination);
    } catch (_) {
      return null;
    }
  }
}