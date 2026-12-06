import 'package:flutter/material.dart';
import 'admin_provider.dart';

class AdminProviderScope extends InheritedNotifier<AdminProvider> {
  const AdminProviderScope({
    super.key,
    required AdminProvider provider,
    required super.child,
  }) : super(notifier: provider);

  static AdminProvider of(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<AdminProviderScope>();

    assert(scope != null, 'AdminProviderScope not found in widget tree.');

    return scope!.notifier!;
  }
}
