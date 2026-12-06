import 'package:flutter/material.dart';

import '../providers/admin_provider.dart';
import '../providers/admin_provider_scope.dart';
import '../screens/admin_dashboard_screen.dart';
import '../screens/admin_users_screen.dart';
import '../screens/admin_businesses_screen.dart';
import '../screens/admin_subscriptions_screen.dart';
import '../screens/admin_payments_screen.dart';
import '../screens/admin_modules_screen.dart';
import '../screens/admin_activity_screen.dart';
import '../screens/admin_monitoring_screen.dart';
import '../screens/admin_settings_screen.dart';
import '../widgets/admin_sidebar.dart';
import '../widgets/admin_topbar.dart';
import '../screens/admin_login_screen.dart';

class AdminShell extends StatefulWidget {
  const AdminShell({super.key});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late final AdminProvider _provider;
  int _selectedIndex = 0;
  bool _sessionReady = false;
  bool _redirecting = false;
  bool _loggingOut = false;

  final List<Widget Function()> _screenBuilders = [
    () => const AdminDashboardScreen(),
    () => const AdminUsersScreen(),
    () => const AdminBusinessesScreen(),
    () => const AdminSubscriptionsScreen(),
    () => const AdminPaymentsScreen(),
    () => const AdminModulesScreen(),
    () => const AdminActivityScreen(),
    () => const AdminMonitoringScreen(),
    () => const AdminSettingsScreen(),
  ];
  final Map<int, Widget> _screens = {};

  List<Widget> _buildScreenChildren() {
    return List<Widget>.generate(_screenBuilders.length, (index) {
      if (index == _selectedIndex) {
        return _screens.putIfAbsent(index, _screenBuilders[index]);
      }
      return _screens[index] ?? const SizedBox.shrink();
    });
  }

  @override
  void initState() {
    super.initState();
    _provider = AdminProvider();
    _provider.addListener(_handleProviderChange);
    _validateSession();
  }

  void _handleProviderChange() {
    if (_sessionReady && !_loggingOut && !_provider.isAuthenticated) {
      _redirectToLogin();
    }
  }

  void _redirectToLogin() {
    if (!mounted || _redirecting) return;
    _redirecting = true;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const AdminLoginScreen()),
      (route) => false,
    );
  }

  Future<void> _validateSession() async {
    final valid = await _provider.checkSession();

    if (!mounted) return;

    if (!valid) {
      _redirectToLogin();
      return;
    }

    await _provider.loadDashboard();

    if (mounted && _provider.isAuthenticated) {
      setState(() => _sessionReady = true);
    } else if (mounted) {
      _redirectToLogin();
    }
  }

  Future<void> _logout() async {
    _loggingOut = true;
    Object? logoutError;
    try {
      await _provider.logout();
    } catch (error) {
      logoutError = error;
    }
    if (!mounted) return;
    _redirectToLogin();
    if (logoutError != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Signed out locally, but the server could not record logout: $logoutError',
              ),
            ),
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _provider.removeListener(_handleProviderChange);
    _provider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_sessionReady) {
      return const Scaffold(
        backgroundColor: Color(0xFFF4F7FC),
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    return AdminProviderScope(
      provider: _provider,
      child: Scaffold(
        key: _scaffoldKey,
        drawer: MediaQuery.of(context).size.width < 768
            ? Drawer(
                child: AdminSidebar(
                  selectedIndex: _selectedIndex,
                  onItemSelected: (index) {
                    setState(() => _selectedIndex = index);
                    _scaffoldKey.currentState?.closeDrawer();
                  },
                  onLogout: _logout,
                ),
              )
            : null,
        body: Row(
          children: [
            if (MediaQuery.of(context).size.width >= 768)
              AdminSidebar(
                selectedIndex: _selectedIndex,
                onItemSelected: (index) {
                  setState(() => _selectedIndex = index);
                },
                onLogout: _logout,
              ),
            Expanded(
              child: Column(
                children: [
                  AdminTopbar(
                    onMenuTap: () => _scaffoldKey.currentState?.openDrawer(),
                    adminName: _provider.adminInfo?['fullName']?.toString(),
                    showMenu: MediaQuery.of(context).size.width < 768,
                  ),
                  Expanded(
                    child: IndexedStack(
                      index: _selectedIndex,
                      children: _buildScreenChildren(),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

