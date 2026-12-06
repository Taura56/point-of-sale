import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import 'login_screen.dart';

import 'package:shared_preferences/shared_preferences.dart';

class AccountCreationScreen extends StatefulWidget {
  final String businessType;

  const AccountCreationScreen({super.key, required this.businessType});

  @override
  State<AccountCreationScreen> createState() => _AccountCreationScreenState();
}

class _AccountCreationScreenState extends State<AccountCreationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _businessNameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  late String _businessType;
  final Set<String> _selectedModules = {};

  static const Map<String, Map<String, String>> _moduleOptions = {
    'cybercafe': {
      'name': 'Cyber Café',
      'description': 'Cyber services and sales',
    },
    'phone_repair': {
      'name': 'Phone Repair',
      'description': 'Repair jobs and customer devices',
    },
    'accessories_shop': {
      'name': 'Accessories Shop',
      'description': 'Accessories stock and sales',
    },
    'retail_shop': {
      'name': 'Retail Shop',
      'description': 'Retail inventory and sales',
    },
    'kinyozi': {
      'name': 'Kinyozi',
      'description': 'Barbershop services and sales',
    },
    'mtush': {
      'name': 'Mtush',
      'description': 'Clothing, shoes, stock and customer balances',
    },
  };
  static const Set<String> _comingSoonModules = {'retail_shop', 'kinyozi'};

  bool get _isMixed => _businessType == 'mixed';

  @override
  void initState() {
    super.initState();
    _businessType = widget.businessType;
  }

  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isRegistered = false;

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      await AuthService.register(
        fullName: _fullNameController.text.trim(),
        email: _emailController.text.trim(),
        phone: _phoneController.text.trim(),
        password: _passwordController.text,
        businessName: _businessNameController.text.trim(),
        businessType: _businessType,
        enabledModules: _isMixed ? _selectedModules.toList() : null,
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('hasCompletedOnboarding', true);

      if (!mounted) return;
      setState(() => _isRegistered = true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString()), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _goToLogin() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) =>
            LoginScreen(initialEmail: _emailController.text.trim()),
      ),
    );
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _businessNameController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FC),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Card(
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: _isRegistered ? _buildSuccess() : _buildForm(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSuccess() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(
          Icons.check_circle_outline,
          size: 64,
          color: Color(0xFF2E7D32),
        ),
        const SizedBox(height: 20),
        const Text(
          'Account created',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        Text(
          'Your business account is ready. Sign in with ${_emailController.text.trim()} to get started.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: _goToLogin,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF1565C0),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 16),
          ),
          child: const Text('GO TO LOGIN'),
        ),
      ],
    );
  }

  Widget _buildForm() {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Image.asset(
            'assets/app_logo.png',
            width: 64,
            height: 64,
            fit: BoxFit.contain,
          ),
          const SizedBox(height: 14),
          const Text(
            'Create your account',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 25, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'Set up your account and business to get started',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 26),
          TextFormField(
            controller: _fullNameController,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Full name',
              prefixIcon: Icon(Icons.person_outline),
              border: OutlineInputBorder(),
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Enter your full name'
                : null,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Email address',
              prefixIcon: Icon(Icons.email_outlined),
              border: OutlineInputBorder(),
            ),
            validator: (value) {
              final email = value?.trim() ?? '';
              if (email.isEmpty) return 'Enter your email address';
              if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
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
              labelText: 'Phone number (optional)',
              prefixIcon: Icon(Icons.phone_outlined),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _businessNameController,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Business name',
              prefixIcon: Icon(Icons.store_outlined),
              border: OutlineInputBorder(),
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Enter your business name'
                : null,
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _businessType,
            decoration: const InputDecoration(
              labelText: 'Business type',
              prefixIcon: Icon(Icons.category_outlined),
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'cybercafe', child: Text('Cyber cafe')),
              DropdownMenuItem(
                value: 'phone_repair',
                child: Text('Phone repair'),
              ),
              DropdownMenuItem(
                value: 'accessories_shop',
                child: Text('Accessories shop'),
              ),
              DropdownMenuItem(value: 'mtush', child: Text('Mtush')),
              DropdownMenuItem(value: 'mixed', child: Text('Mixed business')),
            ],
            onChanged: (value) {
              if (value != null) {
                setState(() {
                  _businessType = value;
                  if (!_isMixed) {
                    _selectedModules.clear();
                    _selectedModules.add(value);
                  }
                });
              }
            },
          ),
          if (_isMixed) ...[
            const SizedBox(height: 16),
            const Text(
              'Choose at least two modules',
              textAlign: TextAlign.left,
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _moduleOptions.entries.map((entry) {
                final key = entry.key;
                final info = entry.value;
                final isSelected = _selectedModules.contains(key);
                final isComingSoon = _comingSoonModules.contains(key);
                return FilterChip(
                  label: Text(
                    isComingSoon
                        ? '${info['name']} · Coming Soon'
                        : info['name']!,
                  ),
                  selected: isSelected,
                  onSelected: _isMixed && !isComingSoon
                      ? (selected) {
                          setState(() {
                            if (selected) {
                              _selectedModules.add(key);
                            } else {
                              _selectedModules.remove(key);
                            }
                          });
                        }
                      : null,
                );
              }).toList(),
            ),
            if (_selectedModules.length < 2)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Select at least two implemented modules to continue.',
                  style: TextStyle(color: Colors.red, fontSize: 12),
                ),
              ),
            if (_selectedModules.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Selected: ${_selectedModules.map((key) => _moduleOptions[key]!['name']).join(', ')}',
                  style: const TextStyle(color: Colors.blueGrey),
                ),
              ),
          ],
          const SizedBox(height: 16),
          TextFormField(
            controller: _passwordController,
            obscureText: _obscurePassword,
            decoration: InputDecoration(
              labelText: 'Password',
              helperText: 'Use at least 8 characters',
              prefixIcon: const Icon(Icons.lock_outline),
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscurePassword ? Icons.visibility : Icons.visibility_off,
                ),
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
            validator: (value) {
              if (value == null || value.isEmpty) return 'Enter a password';
              if (value.length < 8) {
                return 'Password must contain at least 8 characters';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _confirmPasswordController,
            obscureText: _obscureConfirmPassword,
            decoration: InputDecoration(
              labelText: 'Confirm password',
              prefixIcon: const Icon(Icons.lock_outline),
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureConfirmPassword
                      ? Icons.visibility
                      : Icons.visibility_off,
                ),
                onPressed: () => setState(
                  () => _obscureConfirmPassword = !_obscureConfirmPassword,
                ),
              ),
            ),
            validator: (value) => value != _passwordController.text
                ? 'Passwords do not match'
                : null,
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _isLoading || (_isMixed && _selectedModules.length < 2)
                ? null
                : _register,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1565C0),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
            child: _isLoading
                ? const SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : const Text('CREATE ACCOUNT'),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: _goToLogin,
            child: const Text('Already have an account? Log in'),
          ),
        ],
      ),
    );
  }
}
