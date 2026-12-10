import 'package:supabase_flutter/supabase_flutter.dart';

class UserService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // ==========================================
  // GET CURRENT USER PROFILE
  // ==========================================
  Future<Map<String, dynamic>?> getCurrentUserProfile() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return null;

    final response = await _supabase
        .from('users')
        .select()
        .eq('id', user.id)
        .maybeSingle();
    return response;
  }

  // ==========================================
  // UPDATE USER PROFILE
  // ==========================================
  Future<void> updateProfile(Map<String, dynamic> data) async {
    final user = _supabase.auth.currentUser;
    if (user == null) return;
    await _supabase.from('users').update(data).eq('id', user.id);
  }

  // ==========================================
  // SIGN OUT
  // ==========================================
  Future<void> signOut() async {
    await _supabase.auth.signOut();
  }
}