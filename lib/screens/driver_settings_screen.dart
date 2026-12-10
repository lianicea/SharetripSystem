import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/constants/app_colors.dart';
import 'login_screen.dart';

class DriverSettingsScreen extends StatefulWidget {
  const DriverSettingsScreen({super.key});

  @override
  State<DriverSettingsScreen> createState() => _DriverSettingsScreenState();
}

class _DriverSettingsScreenState extends State<DriverSettingsScreen> {
  // Notification Toggles
  bool _rideRequests = true;
  bool _rideUpdates = true;
  bool _messages = true;
  bool _safetyAlerts = true;

  // Appearance Toggle (0 = Light, 1 = Dark)
  int _themeIndex = 0;

  // Loading state para sa logout
  bool _isLoggingOut = false;

  Future<void> _handleLogout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Log Out'),
        content: const Text('Are you sure you want to log out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Log Out'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isLoggingOut = true);

    try {
      await Supabase.instance.client.auth.signOut();
      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => const LoginScreen()),
          (route) => false,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to log out: $e')),
        );
        setState(() => _isLoggingOut = false);
      }
    }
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
              padding: const EdgeInsets.only(top: 50, left: 24, right: 24, bottom: 24),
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
                      width: 40, height: 40,
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), shape: BoxShape.circle),
                      child: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text('Settings', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text('Account, notifications, and appearance', style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 13)),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // ACCOUNT SETTINGS
            _buildSectionTitle('Account Settings'),
            _buildCard(
              children: [
                _buildMenuItem(title: 'Edit Profile', subtitle: 'Update your info'),
                const Divider(height: 1, indent: 16, endIndent: 16),
                _buildMenuItem(title: 'Change Password', subtitle: 'Update your account password'),
                const Divider(height: 1, indent: 16, endIndent: 16),
                _buildMenuItem(title: 'Linked Accounts', subtitle: 'Manage sign-in methods'),
              ],
            ),

            const SizedBox(height: 24),

            // NOTIFICATION SETTINGS
            _buildSectionTitle('Notification Settings'),
            _buildCard(
              children: [
                _buildSwitchItem('Ride Requests', _rideRequests, (val) => setState(() => _rideRequests = val)),
                _buildSwitchItem('Ride Updates', _rideUpdates, (val) => setState(() => _rideUpdates = val)),
                _buildSwitchItem('Messages', _messages, (val) => setState(() => _messages = val)),
                _buildSwitchItem('Safety Alerts', _safetyAlerts, (val) => setState(() => _safetyAlerts = val)),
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
                    _buildThemeToggleButton('Light', 0),
                    _buildThemeToggleButton('Dark', 1),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // OTHER OPTIONS
            _buildCard(
              children: [
                _buildMenuItem(title: 'Language', subtitle: 'English'),
                const Divider(height: 1, indent: 16, endIndent: 16),
                _buildMenuItem(title: 'Switch Role', subtitle: 'Driver mode'),
                const Divider(height: 1, indent: 16, endIndent: 16),
                _buildMenuItem(title: 'Privacy & Safety'),
                const Divider(height: 1, indent: 16, endIndent: 16),
                _buildMenuItem(title: 'Privacy Policy'),
                const Divider(height: 1, indent: 16, endIndent: 16),
                _buildMenuItem(title: 'Terms & Conditions'),
              ],
            ),

            const SizedBox(height: 24),

            // LOG OUT BUTTON
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: _isLoggingOut ? null : _handleLogout,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFE53935),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: _isLoggingOut
                      ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : const Text('Log Out', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          title,
          style: const TextStyle(color: AppColors.textDark, fontSize: 14, fontWeight: FontWeight.w800),
        ),
      ),
    );
  }

  Widget _buildCard({required List<Widget> children}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 8, offset: const Offset(0, 2)),
          ],
        ),
        child: Column(children: children),
      ),
    );
  }

  Widget _buildMenuItem({required String title, String? subtitle}) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      title: Text(
        title,
        style: const TextStyle(color: AppColors.textDark, fontSize: 14, fontWeight: FontWeight.bold),
      ),
      subtitle: subtitle != null
          ? Text(subtitle, style: const TextStyle(color: AppColors.textGrey, fontSize: 12))
          : null,
      trailing: const Icon(Icons.chevron_right, color: AppColors.textGrey, size: 20),
      onTap: () {
        // Dito mo ilalagay yung navigation logic
        if (title == 'Edit Profile') {
          // Navigator.push(context, MaterialPageRoute(builder: (context) => const DriverEditProfileScreen()));
        } else if (title == 'Privacy & Safety') {
          // Navigator.push(context, MaterialPageRoute(builder: (context) => const DriverPrivacySafetyScreen()));
        }
      },
    );
  }

  Widget _buildSwitchItem(String title, bool value, ValueChanged<bool> onChanged) {
    return SwitchListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      title: Text(
        title,
        style: const TextStyle(color: AppColors.textDark, fontSize: 14, fontWeight: FontWeight.bold),
      ),
      value: value,
      onChanged: onChanged,
      activeThumbColor: Colors.white,
      activeTrackColor: const Color(0xFF1B8A5A),
      inactiveThumbColor: Colors.white,
      inactiveTrackColor: const Color(0xFFE0E0E8),
    );
  }

  Widget _buildThemeToggleButton(String label, int index) {
    bool isSelected = _themeIndex == index;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _themeIndex = index;
          });
          // Dito mo ilalagay yung theme change logic kung meron
        },
        child: Container(
          margin: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primaryPurple : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : AppColors.textDark,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ),
    );
  }
}