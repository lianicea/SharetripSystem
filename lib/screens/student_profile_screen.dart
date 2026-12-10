import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import 'student_saved_places_screen.dart';
import 'student_trip_history_screen.dart';
import 'student_edit_profile_screen.dart';
import 'student_privacy_safety_screen.dart';
import 'student_settings_screen.dart';
import 'student_help_support_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'login_screen.dart';

class StudentProfileScreen extends StatelessWidget {
  final Map<String, dynamic>? userProfile;

  const StudentProfileScreen({super.key, this.userProfile});

  @override
  Widget build(BuildContext context) {
    final fullName = userProfile?['full_name'] ?? 'Andrea Jimenez';
    final email = userProfile?['email'] ?? 'a.jimenez@cmdi.edu.ph';
    final school = userProfile?['school'] ?? 'CMDI Main Campus';
    final course = userProfile?['course'] ?? 'BS Information Technology';
    final yearLevel = userProfile?['year_level'] ?? '3rd Year';
    final totalTrips = userProfile?['total_trips']?.toString() ?? '0';
    final rating = userProfile?['rating']?.toString() ?? '5.00';

    return SingleChildScrollView(
      child: Column(
        children: [
          // HEADER
          Container(
            width: double.infinity,
            padding: const EdgeInsets.only(top: 50, left: 24, right: 24, bottom: 30),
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
                        fullName,
                        style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        'STUDENT',
                        style: TextStyle(color: Colors.white70, fontSize: 9, fontWeight: FontWeight.bold, letterSpacing: 1.0),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'CMDI Student',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 13),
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
                  BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 4)),
                ],
              ),
              child: Row(
                children: [
                  _buildStatItem('RIDES', totalTrips),
                  _buildDivider(),
                  _buildStatItem('RATING', rating),
                  _buildDivider(),
                  _buildStatItem('SAVED PLACES', '4'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          // STUDENT INFORMATION
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'STUDENT INFORMATION',
                  style: TextStyle(color: AppColors.textDark, fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 8, offset: const Offset(0, 2)),
                    ],
                  ),
                  child: Column(
                    children: [
                      _buildInfoRow('School Email', email),
                      const Divider(height: 24),
                      _buildInfoRow('School', school),
                      const Divider(height: 24),
                      _buildInfoRow('Course / Program', course),
                      const Divider(height: 24),
                      _buildInfoRow('Year Level', yearLevel),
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
                  BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 8, offset: const Offset(0, 2)),
                ],
              ),
              child: Column(
                children: [
                  _buildMenuItem(context, Icons.favorite_border, 'Saved Places'),
                  const Divider(height: 1, indent: 56),
                  _buildMenuItem(context, Icons.history, 'Ride History'),
                  const Divider(height: 1, indent: 56),
                  _buildMenuItem(context, Icons.edit_outlined, 'Edit Profile'),
                  const Divider(height: 1, indent: 56),
                  _buildMenuItem(context, Icons.notifications_none, 'Notifications'),
                  const Divider(height: 1, indent: 56),
                  _buildMenuItem(context, Icons.security, 'Privacy & Safety'),
                  const Divider(height: 1, indent: 56),
                  _buildMenuItem(context, Icons.settings_outlined, 'Settings'),
                  const Divider(height: 1, indent: 56),
                  _buildMenuItem(context, Icons.help_outline, 'Help & Support'),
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
                onPressed: () async {
                  await Supabase.instance.client.auth.signOut();
                  if (context.mounted) {
                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(builder: (context) => const LoginScreen()),
                      (route) => false,
                    );
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFE53935),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: const Text('Sign Out', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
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
            style: const TextStyle(color: AppColors.textGrey, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.5),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(color: AppColors.textDark, fontSize: 18, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }

  Widget _buildDivider() {
    return Container(height: 30, width: 1, color: AppColors.inputBorder);
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: AppColors.textGrey, fontSize: 13)),
        Flexible(
          child: Text(
            value,
            style: const TextStyle(color: AppColors.textDark, fontSize: 13, fontWeight: FontWeight.bold),
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
  }

  Widget _buildMenuItem(BuildContext context, IconData icon, String title) {
    return ListTile(
      leading: Icon(icon, color: AppColors.primaryPurple, size: 22),
      title: Text(
        title,
        style: const TextStyle(color: AppColors.textDark, fontSize: 14, fontWeight: FontWeight.w500),
      ),
      trailing: const Icon(Icons.chevron_right, color: AppColors.textGrey, size: 20),
      onTap: () {
        if (title == 'Saved Places') {
          Navigator.push(context, MaterialPageRoute(builder: (context) => const StudentSavedPlacesScreen()));
        } else if (title == 'Ride History') {
          Navigator.push(context, MaterialPageRoute(builder: (context) => const StudentTripHistoryScreen()));
        } else if (title == 'Edit Profile') {
          Navigator.push(context, MaterialPageRoute(builder: (context) => const StudentEditProfileScreen()));
        } else if (title == 'Privacy & Safety') {
          Navigator.push(context, MaterialPageRoute(builder: (context) => const StudentPrivacySafetyScreen()));
        } else if (title == 'Settings') {
          Navigator.push(context, MaterialPageRoute(builder: (context) => const StudentSettingsScreen()));
        } else if (title == 'Help & Support') {
          Navigator.push(context, MaterialPageRoute(builder: (context) => const StudentHelpSupportScreen()));
        }
      },
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      dense: true,
    );
  }
}