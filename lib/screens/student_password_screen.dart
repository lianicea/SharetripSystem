
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants/app_colors.dart';
import '../widgets/custom_textfield.dart';
import '../services/auth_service.dart';
import 'student_verify_email_screen.dart';

class StudentPasswordScreen extends StatefulWidget {
  final String fullName;
  final String email;
  final String contactNumber;
  final String course;
  final String role;

  const StudentPasswordScreen({
    super.key,
    required this.fullName,
    required this.email,
    required this.contactNumber,
    required this.course,
    required this.role,
  });

  @override
  State<StudentPasswordScreen> createState() =>
      _StudentPasswordScreenState();
}

class _StudentPasswordScreenState extends State<StudentPasswordScreen> {
  final TextEditingController _passwordController =
      TextEditingController();

  final TextEditingController _confirmPasswordController =
      TextEditingController();

  final AuthService _authService = AuthService();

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
    _passwordController.removeListener(_validatePassword);
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _validatePassword() {
    final text = _passwordController.text;

    if (!mounted) return;

    setState(() {
      _hasMinLength = text.length >= 8;
      _hasUppercase = text.contains(RegExp(r'[A-Z]'));
      _hasNumber = text.contains(RegExp(r'[0-9]'));
    });
  }

  Future<void> _createAccount() async {
    if (_isLoading) return;

    if (!_hasMinLength || !_hasUppercase || !_hasNumber) {
      _showError('Please meet all password requirements.');
      return;
    }

    if (_passwordController.text !=
        _confirmPasswordController.text) {
      _showError('Passwords do not match!');
      return;
    }

    final email = widget.email.trim().toLowerCase();

    if (email.isEmpty || !email.contains('@')) {
      _showError('Please enter a valid email address.');
      return;
    }

    setState(() => _isLoading = true);

    try {
      debugPrint('========== SHARETRIP SIGNUP ==========');
      debugPrint('Starting registration...');
      debugPrint('Email: $email');
      debugPrint('Role: ${widget.role}');

      final response = await _authService.signUp(
        email: email,
        password: _passwordController.text,
        fullName: widget.fullName.trim(),
        role: widget.role,
        contactNumber: widget.contactNumber.trim(),
        course: widget.course,
        school: 'CMDI Main Campus',
      );

      debugPrint('Signup request completed.');
      debugPrint('User created: ${response.user != null}');
      debugPrint('Session available: ${response.session != null}');

      if (!mounted) return;

      if (response.user == null) {
        _showError(
          'Registration was not completed. Please try again.',
        );
        return;
      }

      debugPrint('Navigating to email verification screen.');

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => StudentVerifyEmailScreen(
            email: email,
          ),
        ),
      );
    } on AuthException catch (e, stackTrace) {
      debugPrint('========== AUTH SIGNUP ERROR ==========');
      debugPrint('Message: ${e.message}');
      debugPrint('Status Code: ${e.statusCode}');
      debugPrint('Code: ${e.code}');
      debugPrint('Stack: $stackTrace');
      debugPrint('=======================================');

      if (!mounted) return;

      final message = _getAuthErrorMessage(e);
      _showError(message);
    } catch (e, stackTrace) {
      debugPrint('========== GENERAL SIGNUP ERROR ==========');
      debugPrint('Error: $e');
      debugPrint('Stack: $stackTrace');
      debugPrint('==========================================');

      if (!mounted) return;

      _showError(
        'Registration failed. Please try again. Details: $e',
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  String _getAuthErrorMessage(AuthException e) {
    final message = e.message.toLowerCase();

    if (e.statusCode == '429' ||
        message.contains('rate_limit')) {
      return 'Too many attempts. Please wait before trying again.';
    }

    if (message.contains('already registered') ||
        message.contains('already exists')) {
      return 'This email is already registered. Please sign in instead.';
    }

    if (message.contains('invalid email')) {
      return 'Please enter a valid email address.';
    }

    if (message.contains('password')) {
      return 'Your password does not meet the security requirements.';
    }

    if (message.contains('confirmation email') ||
        message.contains('sending email')) {
      return 'Unable to send the confirmation email. Please try again later or contact the administrator.';
    }

    return e.message;
  }

  void _showError(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 5),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          color: AppColors.textGrey,
          fontSize: 11,
          fontWeight: FontWeight.bold,
          letterSpacing: 1,
        ),
      ),
    );
  }

  Widget _buildCheckItem(String text, bool isValid) {
    return Row(
      children: [
        Icon(
          isValid ? Icons.check_circle : Icons.circle_outlined,
          color: isValid
              ? const Color(0xFF1B8A5A)
              : Colors.grey.shade400,
          size: 18,
        ),
        const SizedBox(width: 8),
        Text(
          text,
          style: TextStyle(
            color: isValid
                ? AppColors.textDark
                : AppColors.textGrey,
            fontSize: 13,
            fontWeight:
                isValid ? FontWeight.w500 : FontWeight.normal,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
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
                bottom: 30,
              ),
              decoration: const BoxDecoration(
                color: AppColors.headerNavy,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GestureDetector(
                    onTap: _isLoading
                        ? null
                        : () => Navigator.pop(context),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.arrow_back,
                            color: Colors.white,
                            size: 14,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Back',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Container(
                        width: 70,
                        height: 70,
                        decoration: BoxDecoration(
                          color: AppColors.primaryPurple,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Icon(
                          Icons.directions_car_filled_rounded,
                          color: Colors.white,
                          size: 36,
                        ),
                      ),
                      const SizedBox(width: 16),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'STUDENT RIDE PORTAL',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.5,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'ShareTrip',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Share the Ride. Connect with Students.',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.verified_user,
                          color: AppColors.greenAccent,
                          size: 16,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'School-verified community rides',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // FORM
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 10),
                  const Text(
                    'Secure your account',
                    style: TextStyle(
                      color: AppColors.textDark,
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Create a strong password for your ShareTrip account.',
                    style: TextStyle(
                      color: AppColors.textGrey,
                      fontSize: 14,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 24),

                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Step 2 of 2',
                        style: TextStyle(
                          color: AppColors.textDark,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '100%',
                        style: TextStyle(
                          color: AppColors.primaryPurple,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: const LinearProgressIndicator(
                      value: 1,
                      minHeight: 8,
                      backgroundColor: Color(0xFFEAEAEA),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        AppColors.primaryPurple,
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),

                  _buildLabel('PASSWORD'),
                  CustomTextField(
                    hint: 'Create a secure password',
                    icon: Icons.lock_outline_rounded,
                    isPassword: true,
                    controller: _passwordController,
                  ),
                  const SizedBox(height: 20),

                  _buildLabel('CONFIRM PASSWORD'),
                  CustomTextField(
                    hint: 'Re-enter your password',
                    icon: Icons.lock_outline_rounded,
                    isPassword: true,
                    controller: _confirmPasswordController,
                  ),
                  const SizedBox(height: 20),

                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAFAFC),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AppColors.inputBorder.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Column(
                      children: [
                        _buildCheckItem(
                          'At least 8 characters',
                          _hasMinLength,
                        ),
                        const SizedBox(height: 10),
                        _buildCheckItem(
                          'One uppercase letter',
                          _hasUppercase,
                        ),
                        const SizedBox(height: 10),
                        _buildCheckItem(
                          'One number',
                          _hasNumber,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 30),

                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed:
                          _isLoading ? null : _createAccount,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryPurple,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              width: 23,
                              height: 23,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2.5,
                              ),
                            )
                          : const Text(
                              'Create account',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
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
}
