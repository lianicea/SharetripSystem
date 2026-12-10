
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  final SupabaseClient _supabase = Supabase.instance.client;

  User? get currentUser => _supabase.auth.currentUser;
  Session? get currentSession => _supabase.auth.currentSession;

  // ==========================================
  // SIGN UP
  // ==========================================
  Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String fullName,
    required String role,
    String? contactNumber,
    String? school,
    String? course,
    String? yearLevel,
    String? licenseNumber,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();

    try {
      debugPrint('ShareTrip: Starting Supabase signup');
      debugPrint('Signup email: $normalizedEmail');

      final response = await _supabase.auth.signUp(
        email: normalizedEmail,
        password: password,
        data: {
          'full_name': fullName.trim(),
          'role': role,
          'contact_number': contactNumber?.trim(),
          'school': school,
          'course': course,
          'year_level': yearLevel,
          'license_number': licenseNumber,
        },
      );

      debugPrint('ShareTrip: Signup request completed');
      debugPrint('User created: ${response.user != null}');
      debugPrint('Session available: ${response.session != null}');

      // Update additional profile information.
      // Profile update errors should not hide a successful signup.
      if (response.user != null) {
        try {
          await _supabase.from('users').update({
            'contact_number': contactNumber?.trim(),
            'school': school,
            'course': course,
            'year_level': yearLevel,
            'license_number': licenseNumber,
          }).eq('id', response.user!.id);

          debugPrint('ShareTrip: Profile update completed');
        } catch (e) {
          debugPrint('ShareTrip profile update error: $e');
        }
      }

      return response;
    } on AuthException catch (e, stackTrace) {
      debugPrint('========== SUPABASE AUTH ERROR ==========');
      debugPrint('Message: ${e.message}');
      debugPrint('Status: ${e.statusCode}');
      debugPrint('Code: ${e.code}');
      debugPrint('Stack: $stackTrace');
      debugPrint('=========================================');

      rethrow;
    } catch (e, stackTrace) {
      debugPrint('========== SIGNUP ERROR ==========');
      debugPrint('Error: $e');
      debugPrint('Stack: $stackTrace');
      debugPrint('==================================');

      rethrow;
    }
  }

  // ==========================================
  // SIGN IN
  // ==========================================
  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    return await _supabase.auth.signInWithPassword(
      email: email.trim().toLowerCase(),
      password: password,
    );
  }

  // ==========================================
  // SIGN OUT
  // ==========================================
  Future<void> signOut() async {
    await _supabase.auth.signOut();
  }

  // ==========================================
  // GET USER PROFILE
  // ==========================================
  Future<Map<String, dynamic>?> getUserProfile(String userId) async {
    return await _supabase
        .from('users')
        .select()
        .eq('id', userId)
        .maybeSingle();
  }

  // ==========================================
  // UPDATE USER PROFILE
  // ==========================================
  Future<void> updateProfile(
    String userId,
    Map<String, dynamic> data,
  ) async {
    await _supabase.from('users').update(data).eq('id', userId);
  }

  // ==========================================
  // CHECK IF EMAIL EXISTS
  // ==========================================
  Future<bool> emailExists(String email) async {
    try {
      final response = await _supabase
          .from('users')
          .select('email')
          .eq('email', email.trim().toLowerCase())
          .maybeSingle();

      return response != null;
    } catch (e) {
      debugPrint('Email existence check error: $e');
      rethrow;
    }
  }

  // ==========================================
  // VERIFY OTP
  // ==========================================
  Future<AuthResponse> verifyOTP({
    required String email,
    required String token,
    OtpType type = OtpType.signup,
  }) async {
    return await _supabase.auth.verifyOTP(
      type: type,
      token: token.trim(),
      email: email.trim().toLowerCase(),
    );
  }

  // ==========================================
  // RESEND OTP
  // ==========================================
  Future<void> resendOTP({
    required String email,
    OtpType type = OtpType.signup,
  }) async {
    await _supabase.auth.resend(
      type: type,
      email: email.trim().toLowerCase(),
    );
  }
}
