
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants/app_colors.dart';
import '../services/theme_service.dart';
import 'login_screen.dart';

class StudentSettingsScreen extends StatefulWidget {
  const StudentSettingsScreen({super.key});

  @override
  State<StudentSettingsScreen> createState() =>
      _StudentSettingsScreenState();
}

class _StudentSettingsScreenState
    extends State<StudentSettingsScreen> {
  final _supabase = Supabase.instance.client;

  bool _rideRequests = true;
  bool _rideUpdates = true;
  bool _messages = true;
  bool _safetyAlerts = true;

  bool _isDarkMode =
      ThemeService.themeMode.value == ThemeMode.dark;

  bool _isLoggingOut = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Map<String, dynamic> get _metadata {
    return Map<String, dynamic>.from(
      _supabase.auth.currentUser?.userMetadata ?? {},
    );
  }

  Map<String, dynamic> get _savedSettings {
    final value = _metadata['sharetrip_settings'];

    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }

    return {};
  }

  void _loadSettings() {
    final settings = _savedSettings;

    setState(() {
      _rideRequests =
          settings['ride_requests'] is bool
              ? settings['ride_requests']
              : true;

      _rideUpdates =
          settings['ride_updates'] is bool
              ? settings['ride_updates']
              : true;

      _messages =
          settings['messages'] is bool
              ? settings['messages']
              : true;

      _safetyAlerts =
          settings['safety_alerts'] is bool
              ? settings['safety_alerts']
              : true;
    });
  }

  Future<void> _saveSettings() async {
    if (_isSaving) return;

    setState(() => _isSaving = true);

    try {
      final updatedMetadata = {
        ..._metadata,
        'sharetrip_settings': {
          'ride_requests': _rideRequests,
          'ride_updates': _rideUpdates,
          'messages': _messages,
          'safety_alerts': _safetyAlerts,
        },
      };

      await _supabase.auth.updateUser(
        UserAttributes(data: updatedMetadata),
      );
    } catch (e) {
      _showMessage('Unable to save settings: $e');
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _updateNotification(
    String type,
    bool value,
  ) async {
    setState(() {
      switch (type) {
        case 'ride_requests':
          _rideRequests = value;
          break;
        case 'ride_updates':
          _rideUpdates = value;
          break;
        case 'messages':
          _messages = value;
          break;
        case 'safety_alerts':
          _safetyAlerts = value;
          break;
      }
    });

    await _saveSettings();
  }

  Future<void> _editProfile() async {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      _showMessage('Please log in again.');
      return;
    }

    final nameController = TextEditingController(
      text: user.userMetadata?['full_name'] ??
          user.userMetadata?['name'] ??
          '',
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit Profile'),
        content: TextField(
          controller: nameController,
          decoration: const InputDecoration(
            labelText: 'Full Name',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () =>
                Navigator.pop(dialogContext, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final name = nameController.text.trim();

    if (name.isEmpty) {
      _showMessage('Name cannot be empty.');
      return;
    }

    try {
      await _supabase.auth.updateUser(
        UserAttributes(
          data: {
            ..._metadata,
            'full_name': name,
            'name': name,
          },
        ),
      );

      _showMessage('Profile updated successfully.');
    } catch (e) {
      _showMessage('Failed to update profile: $e');
    } finally {
      nameController.dispose();
    }
  }

  Future<void> _changePassword() async {
    final passwordController = TextEditingController();
    final confirmController = TextEditingController();

    bool obscurePassword = true;
    bool obscureConfirm = true;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Change Password'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: passwordController,
                obscureText: obscurePassword,
                decoration: InputDecoration(
                  labelText: 'New Password',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: Icon(
                      obscurePassword
                          ? Icons.visibility_off
                          : Icons.visibility,
                    ),
                    onPressed: () {
                      setDialogState(() {
                        obscurePassword = !obscurePassword;
                      });
                    },
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: confirmController,
                obscureText: obscureConfirm,
                decoration: InputDecoration(
                  labelText: 'Confirm Password',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: Icon(
                      obscureConfirm
                          ? Icons.visibility_off
                          : Icons.visibility,
                    ),
                    onPressed: () {
                      setDialogState(() {
                        obscureConfirm = !obscureConfirm;
                      });
                    },
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, true),
              child: const Text('Update Password'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true) {
      passwordController.dispose();
      confirmController.dispose();
      return;
    }

    final password = passwordController.text;
    final confirm = confirmController.text;

    if (password.length < 8 ||
        !RegExp(r'[A-Z]').hasMatch(password) ||
        !RegExp(r'[a-z]').hasMatch(password) ||
        !RegExp(r'[0-9]').hasMatch(password)) {
      _showMessage(
        'Password must have at least 8 characters, uppercase, lowercase and number.',
      );

      passwordController.dispose();
      confirmController.dispose();
      return;
    }

    if (password != confirm) {
      _showMessage('Passwords do not match.');

      passwordController.dispose();
      confirmController.dispose();
      return;
    }

    try {
      await _supabase.auth.updateUser(
        UserAttributes(password: password),
      );

      _showMessage('Password updated successfully.');
    } catch (e) {
      _showMessage('Failed to change password: $e');
    } finally {
      passwordController.dispose();
      confirmController.dispose();
    }
  }

  Future<void> _handleLogout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Log Out'),
        content: const Text(
          'Are you sure you want to log out?',
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () =>
                Navigator.pop(context, true),
            child: const Text('Log Out'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    setState(() => _isLoggingOut = true);

    try {
      await _supabase.auth.signOut();

      if (!mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => const LoginScreen(),
        ),
        (route) => false,
      );
    } catch (e) {
      _showMessage('Failed to log out: $e');

      if (mounted) {
        setState(() => _isLoggingOut = false);
      }
    }
  }

  Future<void> _toggleTheme(bool isDark) async {
    setState(() => _isDarkMode = isDark);
    ThemeService.toggleTheme(isDark);
  }

  void _showInformation(
    String title,
    String message,
  ) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 24,
        vertical: 8,
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          title,
          style: const TextStyle(
            color: AppColors.textDark,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  Widget _buildCard({
    required List<Widget> children,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(children: children),
      ),
    );
  }

  Widget _buildMenuItem({
    required String title,
    String? subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 4,
      ),
      title: Text(
        title,
        style: const TextStyle(
          color: AppColors.textDark,
          fontSize: 14,
          fontWeight: FontWeight.bold,
        ),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle,
              style: const TextStyle(
                color: AppColors.textGrey,
                fontSize: 12,
              ),
            )
          : null,
      trailing: const Icon(
        Icons.chevron_right,
        color: AppColors.textGrey,
        size: 20,
      ),
      onTap: onTap,
    );
  }

  Widget _buildSwitchItem(
    String title,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return SwitchListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 4,
      ),
      title: Text(
        title,
        style: const TextStyle(
          color: AppColors.textDark,
          fontSize: 14,
          fontWeight: FontWeight.bold,
        ),
      ),
      value: value,
      onChanged: onChanged,
      activeThumbColor: Colors.white,
      activeTrackColor: const Color(0xFF1B8A5A),
      inactiveThumbColor: Colors.white,
      inactiveTrackColor: const Color(0xFFE0E0E8),
    );
  }

  Widget _buildThemeToggleButton(
    String label,
    bool isDark,
  ) {
    final selected = _isDarkMode == isDark;

    return Expanded(
      child: GestureDetector(
        onTap: () => _toggleTheme(isDark),
        child: Container(
          margin: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.primaryPurple
                : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: selected
                    ? Colors.white
                    : AppColors.textDark,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // HEADER
            Container(
              width: double.infinity,
              padding: const EdgeInsets.only(
                top: 50,
                left: 24,
                right: 24,
                bottom: 24,
              ),
              decoration: const BoxDecoration(
                color: AppColors.headerNavy,
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(30),
                  bottomRight: Radius.circular(30),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.arrow_back,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Settings',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Account, notifications, and appearance',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.7),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // ACCOUNT SETTINGS
            _buildSectionTitle('Account Settings'),
            _buildCard(
              children: [
                _buildMenuItem(
                  title: 'Edit Profile',
                  subtitle: 'Update your info',
                  onTap: _editProfile,
                ),
                const Divider(
                  height: 1,
                  indent: 16,
                  endIndent: 16,
                ),
                _buildMenuItem(
                  title: 'Change Password',
                  subtitle: 'Update your account password',
                  onTap: _changePassword,
                ),
                const Divider(
                  height: 1,
                  indent: 16,
                  endIndent: 16,
                ),
                _buildMenuItem(
                  title: 'Linked Accounts',
                  subtitle: 'Manage sign-in methods',
                  onTap: () => _showInformation(
                    'Linked Accounts',
                    'Your ShareTrip account currently uses its registered email address for authentication. External account linking is not configured yet.',
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),

            // NOTIFICATION SETTINGS
            _buildSectionTitle('Notification Settings'),
            _buildCard(
              children: [
                _buildSwitchItem(
                  'Ride Requests',
                  _rideRequests,
                  (v) => _updateNotification(
                    'ride_requests',
                    v,
                  ),
                ),
                _buildSwitchItem(
                  'Ride Updates',
                  _rideUpdates,
                  (v) => _updateNotification(
                    'ride_updates',
                    v,
                  ),
                ),
                _buildSwitchItem(
                  'Messages',
                  _messages,
                  (v) => _updateNotification(
                    'messages',
                    v,
                  ),
                ),
                _buildSwitchItem(
                  'Safety Alerts',
                  _safetyAlerts,
                  (v) => _updateNotification(
                    'safety_alerts',
                    v,
                  ),
                ),
                if (_isSaving)
                  const Padding(
                    padding: EdgeInsets.all(8),
                    child: LinearProgressIndicator(),
                  ),
              ],
            ),

            const SizedBox(height: 24),

            // APPEARANCE
            _buildSectionTitle('Appearance'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Container(
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFF0F1F5),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    _buildThemeToggleButton('Light', false),
                    _buildThemeToggleButton('Dark', true),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // OTHER OPTIONS
            _buildCard(
              children: [
                _buildMenuItem(
                  title: 'Language',
                  subtitle: 'English',
                  onTap: () => _showInformation(
                    'Language',
                    'English is the currently configured language. Additional language support is not configured yet.',
                  ),
                ),
                const Divider(
                  height: 1,
                  indent: 16,
                  endIndent: 16,
                ),
                _buildMenuItem(
                  title: 'Privacy & Safety',
                  onTap: () => _showInformation(
                    'Privacy & Safety',
                    'Keep your account credentials private. Only share ride details with the appropriate ShareTrip users.',
                  ),
                ),
                const Divider(
                  height: 1,
                  indent: 16,
                  endIndent: 16,
                ),
                _buildMenuItem(
                  title: 'Privacy Policy',
                  onTap: () => _showInformation(
                    'Privacy Policy',
                    'ShareTrip privacy policy information should be provided through the official project policy document.',
                  ),
                ),
                const Divider(
                  height: 1,
                  indent: 16,
                  endIndent: 16,
                ),
                _buildMenuItem(
                  title: 'Terms & Conditions',
                  onTap: () => _showInformation(
                    'Terms & Conditions',
                    'ShareTrip terms and conditions should be provided through the official project terms document.',
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),

            // LOG OUT
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: _isLoggingOut
                      ? null
                      : _handleLogout,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFE53935),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: _isLoggingOut
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          'Log Out',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
            ),

            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }
}
