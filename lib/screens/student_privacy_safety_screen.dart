import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';

class StudentPrivacySafetyScreen extends StatefulWidget {
  const StudentPrivacySafetyScreen({super.key});

  @override
  State<StudentPrivacySafetyScreen> createState() => _StudentPrivacySafetyScreenState();
}

class _StudentPrivacySafetyScreenState extends State<StudentPrivacySafetyScreen> {
  // State para sa mga Toggles
  bool _locationSharing = true;
  bool _profileVisibility = true;
  bool _rideSafetyAlerts = true;
  bool _emergencyContact = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // ==========================================
            // HEADER
            // ==========================================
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
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Privacy & Safety',
                    style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Manage your privacy and safety settings',
                    style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 13),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // ==========================================
            // ACCOUNT PRIVACY SECTION
            // ==========================================
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Account Privacy',
                    style: TextStyle(color: AppColors.textDark, fontSize: 14, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 8, offset: const Offset(0, 2)),
                      ],
                    ),
                    child: Column(
                      children: [
                        _buildSwitchItem(
                          title: 'Location Sharing',
                          subtitle: 'Share your location during rides',
                          value: _locationSharing,
                          onChanged: (val) {
                            setState(() {
                              _locationSharing = val;
                            });
                          },
                        ),
                        const Divider(height: 1, indent: 16, endIndent: 16),
                        _buildSwitchItem(
                          title: 'Profile Visibility',
                          subtitle: 'Make profile visible during trips',
                          value: _profileVisibility,
                          onChanged: (val) {
                            setState(() {
                              _profileVisibility = val;
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // ==========================================
            // RIDE SAFETY SECTION
            // ==========================================
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Ride Safety',
                    style: TextStyle(color: AppColors.textDark, fontSize: 14, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 8, offset: const Offset(0, 2)),
                      ],
                    ),
                    child: Column(
                      children: [
                        _buildSwitchItem(
                          title: 'Ride Safety Alerts',
                          subtitle: 'Receive alerts during rides',
                          value: _rideSafetyAlerts,
                          onChanged: (val) {
                            setState(() {
                              _rideSafetyAlerts = val;
                            });
                          },
                        ),
                        const Divider(height: 1, indent: 16, endIndent: 16),
                        _buildSwitchItem(
                          title: 'Emergency Contact',
                          subtitle: 'Notify contact in emergencies',
                          value: _emergencyContact,
                          onChanged: (val) {
                            setState(() {
                              _emergencyContact = val;
                            });
                          },
                        ),
                        const Divider(height: 1, indent: 16, endIndent: 16),
                        
                        // NAVIGATION ITEMS
                        _buildMenuItem(title: 'Blocked Users'),
                        const Divider(height: 1, indent: 16, endIndent: 16),
                        _buildMenuItem(title: 'Report a User'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  // Helper Widgets
  Widget _buildSwitchItem({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return SwitchListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      title: Text(
        title,
        style: const TextStyle(color: AppColors.textDark, fontSize: 14, fontWeight: FontWeight.bold),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(color: AppColors.textGrey, fontSize: 12),
      ),
      value: value,
      onChanged: onChanged,
      activeColor: Colors.white,
      activeTrackColor: const Color(0xFF1B8A5A), // Green track color
      inactiveThumbColor: Colors.white,
      inactiveTrackColor: const Color(0xFFE0E0E8),
    );
  }

  Widget _buildMenuItem({required String title}) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      title: Text(
        title,
        style: const TextStyle(color: AppColors.textDark, fontSize: 14, fontWeight: FontWeight.bold),
      ),
      trailing: const Icon(Icons.chevron_right, color: AppColors.textGrey, size: 20),
      onTap: () {
        // TODO: Navigation Logic
      },
    );
  }
}