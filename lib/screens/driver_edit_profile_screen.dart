import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/constants/app_colors.dart';
import '../widgets/custom_textfield.dart';
import '../services/user_service.dart';

class DriverEditProfileScreen extends StatefulWidget {
  const DriverEditProfileScreen({super.key});

  @override
  State<DriverEditProfileScreen> createState() => _DriverEditProfileScreenState();
}

class _DriverEditProfileScreenState extends State<DriverEditProfileScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _contactController = TextEditingController();
  final TextEditingController _plateController = TextEditingController();
  final TextEditingController _modelController = TextEditingController();
  final TextEditingController _colorController = TextEditingController();
  
  final UserService _userService = UserService();
  bool _isLoading = true;
  bool _isSaving = false;

  Map<String, dynamic>? _vehicleInfo;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) return;

      final profile = await _userService.getCurrentUserProfile();
      final vehicleResponse = await Supabase.instance.client
          .from('vehicles')
          .select()
          .eq('driver_id', user.id)
          .maybeSingle();

      if (mounted) {
        setState(() {
          _nameController.text = profile?['full_name'] ?? '';
          _contactController.text = profile?['contact_number'] ?? '';
          _vehicleInfo = vehicleResponse;
          _plateController.text = vehicleResponse?['plate_number'] ?? '';
          _modelController.text = vehicleResponse?['make_model'] ?? '';
          _colorController.text = vehicleResponse?['color'] ?? '';
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('❌ Error loading profile: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _saveChanges() async {
    setState(() => _isSaving = true);
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) throw Exception('Not logged in');

      await Supabase.instance.client.from('users').update({
        'full_name': _nameController.text.trim(),
        'contact_number': _contactController.text.trim(),
      }).eq('id', user.id);

      if (_vehicleInfo != null) {
        await Supabase.instance.client.from('vehicles').update({
          'plate_number': _plateController.text.trim(),
          'make_model': _modelController.text.trim(),
          'color': _colorController.text.trim(),
        }).eq('driver_id', user.id);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile updated successfully!'), backgroundColor: Colors.green),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save: ${e.toString()}'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _contactController.dispose();
    _plateController.dispose();
    _modelController.dispose();
    _colorController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primaryPurple))
          : SingleChildScrollView(
              child: Column(
                children: [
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
                        const Text('Edit Profile', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text('Update your personal and vehicle information', style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 13)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildLabel('Full Name'),
                        CustomTextField(hint: 'Enter full name', icon: Icons.person_outline, controller: _nameController),
                        const SizedBox(height: 16),
                        _buildLabel('Contact Number'),
                        CustomTextField(hint: 'Enter contact number', icon: Icons.phone_outlined, keyboardType: TextInputType.phone, controller: _contactController),
                        const SizedBox(height: 24),
                        const Text('VEHICLE INFORMATION', style: TextStyle(color: AppColors.textDark, fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 0.5)),
                        const SizedBox(height: 12),
                        _buildLabel('Plate Number'),
                        CustomTextField(hint: 'Enter plate number', icon: Icons.confirmation_number_outlined, controller: _plateController),
                        const SizedBox(height: 16),
                        _buildLabel('Make / Model'),
                        CustomTextField(hint: 'Enter make / model', icon: Icons.directions_car_outlined, controller: _modelController),
                        const SizedBox(height: 16),
                        _buildLabel('Color'),
                        CustomTextField(hint: 'Enter color', icon: Icons.color_lens_outlined, controller: _colorController),
                        const SizedBox(height: 30),
                        Row(
                          children: [
                            Expanded(
                              child: SizedBox(
                                height: 56,
                                child: OutlinedButton(
                                  onPressed: () => Navigator.pop(context),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.primaryPurple,
                                    side: BorderSide(color: AppColors.primaryPurple.withValues(alpha: 0.5)),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                  child: const Text('Cancel', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: SizedBox(
                                height: 56,
                                child: ElevatedButton(
                                  onPressed: _isSaving ? null : _saveChanges,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primaryPurple,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                  child: _isSaving
                                      ? const CircularProgressIndicator(color: Colors.white)
                                      : const Text('Save Changes', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 30),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Text(text, style: const TextStyle(color: AppColors.textGrey, fontSize: 12, fontWeight: FontWeight.bold)),
    );
  }
}