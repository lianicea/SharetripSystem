
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants/app_colors.dart';
import '../services/user_service.dart';
import 'driver_edit_profile_screen.dart';
import 'driver_settings_screen.dart';
import 'driver_documents_screen.dart';
import 'driver_trip_history_screen.dart';
import 'driver_help_support_screen.dart';
import 'driver_privacy_safety_screen.dart';
import 'login_screen.dart';

class DriverProfileScreen extends StatefulWidget {
  const DriverProfileScreen({super.key});

  @override
  State<DriverProfileScreen> createState() => _DriverProfileScreenState();
}

class _DriverProfileScreenState extends State<DriverProfileScreen> {
  final UserService _userService = UserService();

  Map<String, dynamic>? _userProfile;
  Map<String, dynamic>? _vehicleInfo;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final profile = await _userService.getCurrentUserProfile();
      Map<String, dynamic>? vehicle;

      if (profile != null) {
        vehicle = await Supabase.instance.client
            .from('vehicles')
            .select()
            .eq('driver_id', profile['id'])
            .maybeSingle();
      }

      if (mounted) {
        setState(() {
          _userProfile = profile;
          _vehicleInfo = vehicle;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _signOut() async {
    await Supabase.instance.client.auth.signOut();

    if (mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (context) => const LoginScreen(),
        ),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: _isLoading
          ? const Center(
              child: CircularProgressIndicator(
                color: AppColors.primaryPurple,
              ),
            )
          : Column(
              children: [
                // HEADER
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.only(
                    top: 50,
                    left: 24,
                    right: 24,
                    bottom: 30,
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
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              _userProfile?['full_name'] ?? 'Driver',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text(
                              'DRIVER',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.0,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Student Driver · CMDI Main Campus',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.7),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // STATS CARD
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.03),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        _buildStatItem(
                          'TRIPS',
                          _userProfile?['total_trips']?.toString() ?? '0',
                        ),
                        _buildDivider(),
                        _buildStatItem(
                          'RATING',
                          _userProfile?['rating']?.toString() ?? '5.00',
                        ),
                        _buildDivider(),
                        _buildStatItem(
                          'VERIFIED',
                          _userProfile?['is_verified'] == true ? 'Yes' : 'No',
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // VEHICLE INFORMATION
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'VEHICLE INFORMATION',
                        style: TextStyle(
                          color: AppColors.textDark,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(20),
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
                        child: Column(
                          children: [
                            _buildInfoRow(
                              'Vehicle Type',
                              _vehicleInfo?['vehicle_type'] ?? 'Not set',
                            ),
                            const Divider(height: 24),
                            _buildInfoRow(
                              'Plate Number',
                              _vehicleInfo?['plate_number'] ?? 'Not set',
                            ),
                            const Divider(height: 24),
                            _buildInfoRow(
                              'Make / Model',
                              _vehicleInfo?['make_model'] ?? 'Not set',
                            ),
                            const Divider(height: 24),
                            _buildInfoRow(
                              'Color',
                              _vehicleInfo?['color'] ?? 'Not set',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // MENU LIST
                Padding(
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
                    child: Column(
                      children: [
                        _buildMenuItem(
                          context,
                          Icons.badge_outlined,
                          'Verification Documents',
                        ),
                        const Divider(height: 1, indent: 56),
                        _buildMenuItem(
                          context,
                          Icons.edit_outlined,
                          'Edit Profile',
                        ),
                        const Divider(height: 1, indent: 56),
                        _buildMenuItem(
                          context,
                          Icons.history,
                          'Trip History',
                        ),
                        const Divider(height: 1, indent: 56),
                        _buildMenuItem(
                          context,
                          Icons.security,
                          'Privacy & Safety',
                        ),
                        const Divider(height: 1, indent: 56),
                        _buildMenuItem(
                          context,
                          Icons.settings_outlined,
                          'Settings',
                        ),
                        const Divider(height: 1, indent: 56),
                        _buildMenuItem(
                          context,
                          Icons.help_outline,
                          'Help & Support',
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // SIGN OUT
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: _signOut,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFE53935),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Text(
                        'Sign Out',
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
    );
  }

  Widget _buildStatItem(String label, String value) {
    return Expanded(
      child: Column(
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textGrey,
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: AppColors.textDark,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDivider() {
    return Container(
      height: 30,
      width: 1,
      color: AppColors.inputBorder,
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.textGrey,
            fontSize: 13,
          ),
        ),
        Flexible(
          child: Text(
            value,
            style: const TextStyle(
              color: AppColors.textDark,
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
  }

  Widget _buildMenuItem(
    BuildContext context,
    IconData icon,
    String title,
  ) {
    return ListTile(
      leading: Icon(
        icon,
        color: AppColors.primaryPurple,
        size: 22,
      ),
      title: Text(
        title,
        style: const TextStyle(
          color: AppColors.textDark,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
      trailing: const Icon(
        Icons.chevron_right,
        color: AppColors.textGrey,
        size: 20,
      ),
      onTap: () async {
        if (title == 'Verification Documents') {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const DriverDocumentsScreen(),
            ),
          );
        } else if (title == 'Edit Profile') {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const DriverEditProfileScreen(),
            ),
          );

          if (result == true) {
            _loadData();
          }
        } else if (title == 'Trip History') {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const DriverTripHistoryScreen(),
            ),
          );
        } else if (title == 'Privacy & Safety') {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const DriverPrivacySafetyScreen(),
            ),
          );
        } else if (title == 'Settings') {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const DriverSettingsScreen(),
            ),
          );
        } else if (title == 'Help & Support') {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const DriverHelpSupportScreen(),
            ),
          );
        }
      },
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 2,
      ),
      dense: true,
    );
  }
}
