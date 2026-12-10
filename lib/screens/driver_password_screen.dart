import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/constants/app_colors.dart';
import '../widgets/custom_textfield.dart';
import '../services/auth_service.dart';
import '../services/document_service.dart';
import 'driver_verify_email_screen.dart';

class DriverPasswordScreen extends StatefulWidget {
  final String fullName;
  final String email;
  final String contactNumber;
  final String course;
  final String licenseNumber;
  final String role;
  // Vehicle info
  final String? vehicleType;
  final String? plateNumber;
  final String? makeModel;
  final int? seatsAvailable;
  final String? vehicleColor;
  // Documents (PlatformFile para web & mobile compatible)
  final PlatformFile? licenseDoc;
  final PlatformFile? orCrDoc;
  final PlatformFile? schoolIdDoc;

  const DriverPasswordScreen({
    super.key,
    required this.fullName,
    required this.email,
    required this.contactNumber,
    required this.course,
    required this.licenseNumber,
    this.role = 'driver',
    this.vehicleType,
    this.plateNumber,
    this.makeModel,
    this.seatsAvailable,
    this.vehicleColor,
    this.licenseDoc,
    this.orCrDoc,
    this.schoolIdDoc,
  });

  @override
  State<DriverPasswordScreen> createState() => _DriverPasswordScreenState();
}

class _DriverPasswordScreenState extends State<DriverPasswordScreen> {
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController = TextEditingController();
  final AuthService _authService = AuthService();
  final DocumentService _documentService = DocumentService();

  bool _hasMinLength = false;
  bool _hasUppercase = false;
  bool _hasNumber = false;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _passwordController.addListener(_validatePassword);
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _validatePassword() {
    final text = _passwordController.text;
    setState(() {
      _hasMinLength = text.length >= 8;
      _hasUppercase = text.contains(RegExp(r'[A-Z]'));
      _hasNumber = text.contains(RegExp(r'[0-9]'));
    });
  }

  Future<void> _createAccount() async {
    if (!_hasMinLength || !_hasUppercase || !_hasNumber) {
      _showError('Please meet all password requirements.');
      return;
    }
    if (_passwordController.text != _confirmPasswordController.text) {
      _showError('Passwords do not match!');
      return;
    }

    setState(() => _isLoading = true);

    try {
      // STEP 1: SIGN UP SA SUPABASE
      final response = await _authService.signUp(
        email: widget.email,
        password: _passwordController.text,
        fullName: widget.fullName,
        role: widget.role,
        contactNumber: widget.contactNumber,
        course: widget.course,
        school: 'CMDI Main Campus',
        licenseNumber: widget.licenseNumber,
      );

      if (response.user == null) {
        throw Exception('Signup failed');
      }

      final userId = response.user!.id;
      debugPrint('✅ User signed up: $userId');

      // STEP 2: SAVE VEHICLE INFO
      if (widget.vehicleType != null) {
        try {
          await Supabase.instance.client.from('vehicles').insert({
            'driver_id': userId,
            'vehicle_type': widget.vehicleType,
            'plate_number': widget.plateNumber,
            'make_model': widget.makeModel,
            'color': widget.vehicleColor,
            'seats_available': widget.seatsAvailable,
          });
          debugPrint('✅ Vehicle info saved');
        } catch (e) {
          debugPrint('❌ Vehicle insert failed: $e');
        }
      }

      // STEP 3: UPLOAD DOCUMENTS (with detailed logging)
      try {
        if (widget.licenseDoc != null) {
          debugPrint('📤 Uploading license...');
          await _documentService.uploadDocument(
            file: widget.licenseDoc!,
            documentType: 'license',
            driverId: userId,
          );
          debugPrint('✅ License uploaded');
        } else {
          debugPrint('⚠️ License doc is null');
        }

        if (widget.orCrDoc != null) {
          debugPrint('📤 Uploading OR/CR...');
          await _documentService.uploadDocument(
            file: widget.orCrDoc!,
            documentType: 'or_cr',
            driverId: userId,
          );
          debugPrint('✅ OR/CR uploaded');
        } else {
          debugPrint('⚠️ OR/CR doc is null');
        }

        if (widget.schoolIdDoc != null) {
          debugPrint('📤 Uploading School ID...');
          await _documentService.uploadDocument(
            file: widget.schoolIdDoc!,
            documentType: 'school_id',
            driverId: userId,
          );
          debugPrint('✅ School ID uploaded');
        } else {
          debugPrint('⚠️ School ID doc is null');
        }
      } catch (e) {
        debugPrint('❌ Document upload failed: $e');
      }

      // STEP 4: NAVIGATE TO OTP
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => DriverVerifyEmailScreen(email: widget.email),
          ),
        );
      }
    } on AuthException catch (e) {
      if (mounted) {
        String errorMessage = 'Registration failed';
        if (e.message.contains('rate_limit') || e.statusCode == '429') {
          errorMessage = 'Too many attempts. Please wait 60 seconds.';
        } else if (e.message.contains('already registered')) {
          errorMessage = 'This email is already registered. Please sign in.';
        } else {
          errorMessage = e.message;
        }
        _showError(errorMessage);
      }
    } catch (e) {
      if (mounted) {
        _showError('Registration failed: ${e.toString()}');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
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
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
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
                  const Text('Secure your account', style: TextStyle(color: AppColors.textDark, fontSize: 28, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  const Text('Create a strong password for your ShareTrip Drive account.', style: TextStyle(color: AppColors.textGrey, fontSize: 14, height: 1.5)),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: const [
                      Text('Step 3 of 3', style: TextStyle(color: AppColors.textDark, fontSize: 12, fontWeight: FontWeight.bold)),
                      Text('100%', style: TextStyle(color: AppColors.primaryPurple, fontSize: 12, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(
                      value: 1.0,
                      minHeight: 8,
                      backgroundColor: Colors.grey.shade200,
                      valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primaryPurple),
                    ),
                  ),
                  const SizedBox(height: 32),
                  _buildLabel('PASSWORD'),
                  CustomTextField(hint: 'Create a secure password', icon: Icons.lock_outline_rounded, isPassword: true, controller: _passwordController),
                  const SizedBox(height: 20),
                  _buildLabel('CONFIRM PASSWORD'),
                  CustomTextField(hint: 'Re-enter your password', icon: Icons.lock_outline_rounded, isPassword: true, controller: _confirmPasswordController),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAFAFC),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.inputBorder.withValues(alpha: 0.5)),
                    ),
                    child: Column(
                      children: [
                        _buildCheckItem('At least 8 characters', _hasMinLength),
                        const SizedBox(height: 10),
                        _buildCheckItem('One uppercase letter', _hasUppercase),
                        const SizedBox(height: 10),
                        _buildCheckItem('One number', _hasNumber),
                      ],
                    ),
                  ),
                  const SizedBox(height: 30),
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _createAccount,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryPurple,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      child: _isLoading
                          ? const CircularProgressIndicator(color: Colors.white)
                          : const Text('Create account', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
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

  Widget _buildCheckItem(String text, bool isValid) {
    return Row(
      children: [
        Icon(Icons.check, color: isValid ? const Color(0xFF1B8A5A) : Colors.grey.shade400, size: 18),
        const SizedBox(width: 8),
        Text(text, style: TextStyle(color: isValid ? AppColors.textDark : AppColors.textGrey, fontSize: 13, fontWeight: isValid ? FontWeight.w500 : FontWeight.normal)),
      ],
    );
  }
}