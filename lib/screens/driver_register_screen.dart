import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../widgets/custom_textfield.dart';
import 'driver_vehicle_screen.dart';

class DriverRegisterScreen extends StatefulWidget {
  const DriverRegisterScreen({super.key});

  @override
  State<DriverRegisterScreen> createState() => _DriverRegisterScreenState();
}

class _DriverRegisterScreenState extends State<DriverRegisterScreen> {
  String? _selectedCourse;
  final List<String> _courses = [
  'BS Entrepreneurship',
  'BS Accountancy',
  'BS Accounting Information System',
  'BS Information System',
  'BS Tourism Management',
  'BS Criminology',
];

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _contactController = TextEditingController();
  final TextEditingController _licenseController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _contactController.dispose();
    _licenseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SingleChildScrollView(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.only(top: 50, left: 24, right: 24, bottom: 30),
              decoration: const BoxDecoration(color: AppColors.headerNavy),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.arrow_back, color: Colors.white, size: 14),
                          SizedBox(width: 4),
                          Text('Back', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 70, height: 70,
                        decoration: BoxDecoration(color: AppColors.primaryPurple, borderRadius: BorderRadius.circular(20)),
                        child: const Icon(Icons.directions_car_filled_rounded, color: Colors.white, size: 36),
                      ),
                      const SizedBox(width: 16),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('STUDENT DRIVER PORTAL', style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
                            SizedBox(height: 4),
                            Text('ShareTrip Drive', style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800, height: 1.1)),
                            SizedBox(height: 4),
                            Text('Share the Ride. Connect with Students.', style: TextStyle(color: Colors.white70, fontSize: 12)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 10),
                  const Text('Apply as a student driver', style: TextStyle(color: AppColors.textDark, fontSize: 28, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  const Text('Use your school details to join the verified ShareTrip community.', style: TextStyle(color: AppColors.textGrey, fontSize: 14, height: 1.5)),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: const [
                      Text('Step 1 of 3', style: TextStyle(color: AppColors.textDark, fontSize: 12, fontWeight: FontWeight.bold)),
                      Text('33%', style: TextStyle(color: AppColors.primaryPurple, fontSize: 12, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(
                      value: 0.33,
                      minHeight: 8,
                      backgroundColor: Colors.grey.shade200,
                      valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primaryPurple),
                    ),
                  ),
                  const SizedBox(height: 32),
                  _buildLabel('FULL NAME'),
                  CustomTextField(hint: 'Juan Dela Cruz', icon: Icons.person_outline, controller: _nameController),
                  const SizedBox(height: 20),
                  _buildLabel('SCHOOL EMAIL'),
                  CustomTextField(hint: 'name@school.edu.ph', icon: Icons.email_outlined, keyboardType: TextInputType.emailAddress, controller: _emailController),
                  const SizedBox(height: 20),
                  _buildLabel('CONTACT NUMBER'),
                  CustomTextField(hint: '09XXXXXXXXX', icon: Icons.phone_outlined, keyboardType: TextInputType.phone, controller: _contactController),
                  const SizedBox(height: 20),
                  _buildLabel('COURSE'),
                  DropdownButtonFormField<String>(
                    value: _selectedCourse,
                    decoration: InputDecoration(
                      hintText: 'Select your course',
                      hintStyle: const TextStyle(color: AppColors.hintText, fontSize: 14),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.inputBorder, width: 1.5)),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.primaryPurple, width: 1.5)),
                    ),
                    icon: const Icon(Icons.keyboard_arrow_down, color: AppColors.textGrey),
                    items: _courses.map((course) => DropdownMenuItem(value: course, child: Text(course, style: const TextStyle(fontSize: 14)))).toList(),
                    onChanged: (value) => setState(() => _selectedCourse = value),
                  ),
                  const SizedBox(height: 20),
                  _buildLabel('ROLE AT SCHOOL'),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.inputBorder, width: 1.5)),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Student', style: TextStyle(fontSize: 14, color: AppColors.textDark)),
                        Icon(Icons.keyboard_arrow_down, color: AppColors.textGrey),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  _buildLabel('LICENSE NUMBER'),
                  CustomTextField(hint: 'N01-23-456789', icon: Icons.badge_outlined, controller: _licenseController),
                  const SizedBox(height: 30),
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: () {
                        if (_nameController.text.isEmpty ||
                            _emailController.text.isEmpty ||
                            _contactController.text.isEmpty ||
                            _selectedCourse == null ||
                            _licenseController.text.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Please fill in all fields first.')),
                          );
                          return;
                        }

                        // NAVIGATE TO VEHICLE SCREEN WITH DATA
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => DriverVehicleScreen(
                              fullName: _nameController.text.trim(),
                              email: _emailController.text.trim(),
                              contactNumber: _contactController.text.trim(),
                              course: _selectedCourse!,
                              licenseNumber: _licenseController.text.trim(),
                            ),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryPurple,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      child: const Text('Continue', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: TextButton(
                      onPressed: () => Navigator.popUntil(context, (route) => route.isFirst),
                      child: const Text.rich(
                        TextSpan(
                          text: 'Already registered? ',
                          style: TextStyle(color: AppColors.textGrey, fontSize: 14),
                          children: [
                            TextSpan(text: 'Sign in', style: TextStyle(color: AppColors.primaryPurple, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                    ),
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
      child: Text(text, style: const TextStyle(color: AppColors.textGrey, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.0)),
    );
  }
}