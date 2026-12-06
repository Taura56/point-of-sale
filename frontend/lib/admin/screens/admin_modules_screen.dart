import 'package:flutter/material.dart';

import '../providers/admin_provider_scope.dart';
import '../providers/admin_provider.dart';

class AdminModulesScreen extends StatefulWidget {
  const AdminModulesScreen({super.key});

  @override
  State<AdminModulesScreen> createState() => _AdminModulesScreenState();
}

class _AdminModulesScreenState extends State<AdminModulesScreen> {
  bool _isLoading = false;
  bool _didLoadModules = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didLoadModules) {
      _didLoadModules = true;
      _loadModules();
    }
  }

  Future<void> _loadModules() async {
    final provider = AdminProviderScope.of(context);
    setState(() {
      _isLoading = true;
    });
    try {
      await provider.loadModules();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _toggleModule(String key, bool currentValue) async {
    final provider = AdminProviderScope.of(context);
    try {
      await provider.toggleModule(key, !currentValue);
      await _loadModules();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Module ${!currentValue ? 'enabled' : 'disabled'} successfully',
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

  Color _categoryColor(String category) {
    switch (category) {
      case 'core':
        return Colors.red;
      case 'premium':
        return Colors.purple;
      case 'optional':
        return Colors.blue;
      default:
        return Colors.grey;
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
              provider.error ?? 'Unable to load modules.',
              style: const TextStyle(color: Color(0xFF17324D), fontSize: 13),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }

  Widget _buildModuleTable(List<dynamic> modules, AdminProvider provider) {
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
                    'Module',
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
                    'Category',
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
          if (modules.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Column(
                  children: [
                    const Icon(
                      Icons.extension,
                      size: 48,
                      color: Color(0xFF90A4AE),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No modules found.',
                      style: TextStyle(color: Colors.grey[600], fontSize: 14),
                    ),
                  ],
                ),
              ),
            )
          else
            ...modules.map((m) => _buildModuleRow(m, provider)),
        ],
      ),
    );
  }

  Widget _buildModuleRow(dynamic m, AdminProvider provider) {
    final key = m['key']?.toString() ?? '';
    final name = m['name']?.toString() ?? 'Unknown';
    final description = m['description']?.toString() ?? '';
    final isAvailable = m['isAvailable'] ?? false;
    final category = m['category']?.toString() ?? 'optional';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFEAF0F6))),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    color: Color(0xFF17324D),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (description.isNotEmpty)
                  Text(
                    description,
                    style: const TextStyle(
                      color: Color(0xFF56738F),
                      fontSize: 11,
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: _categoryColor(category).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                category.toUpperCase(),
                style: TextStyle(
                  color: _categoryColor(category),
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: isAvailable
                    ? Colors.green.withValues(alpha: 0.1)
                    : Colors.grey.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                isAvailable ? 'ENABLED' : 'DISABLED',
                style: TextStyle(
                  color: isAvailable ? Colors.green : Colors.grey,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (category != 'core')
                  IconButton(
                    icon: Icon(
                      isAvailable ? Icons.toggle_on : Icons.toggle_off,
                      color: isAvailable ? Colors.green : Colors.grey,
                      size: 20,
                    ),
                    onPressed: () => _toggleModule(key, isAvailable),
                    tooltip: isAvailable ? 'Disable Module' : 'Enable Module',
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = AdminProviderScope.of(context);
    final modules = provider.modules;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FC),
      body: RefreshIndicator(
        onRefresh: _loadModules,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Module Management',
                style: TextStyle(
                  color: Color(0xFF17324D),
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              if (_isLoading && modules.isEmpty)
                const Center(child: CircularProgressIndicator())
              else if (provider.error != null && modules.isEmpty)
                _errorPanel(provider, _loadModules)
              else ...[
                _buildModuleTable(modules, provider),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
