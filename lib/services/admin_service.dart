
import 'package:supabase_flutter/supabase_flutter.dart';

class AdminService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // ==========================================
  // CHECK IF ADMIN
  // ==========================================
  Future<bool> isAdmin() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return false;

    final profile = await _supabase
        .from('users')
        .select('role')
        .eq('id', user.id)
        .maybeSingle();

    return profile?['role'] == 'admin';
  }

  // ==========================================
  // GET DASHBOARD STATS
  // ==========================================
  Future<Map<String, int>> getStats() async {
    final users = await _supabase.from('users').select('role');

    final trips = await _supabase.from('trips').select('status');

    final pendingDocs = await _supabase
        .from('driver_documents')
        .select('id')
        .eq('status', 'pending');

    final students =
        users.where((u) => u['role'] == 'student').length;

    final drivers =
        users.where((u) => u['role'] == 'driver').length;

    final completedTrips =
        trips.where((t) => t['status'] == 'completed').length;

    return {
      'students': students,
      'drivers': drivers,
      'totalTrips': trips.length,
      'completedTrips': completedTrips,
      'pendingDocuments': pendingDocs.length,
    };
  }

  // ==========================================
  // GET ALL PENDING DOCUMENTS
  // ==========================================
  Future<List<Map<String, dynamic>>> getPendingDocuments() async {
    final response = await _supabase
        .from('driver_documents')
        .select('*, driver:users!driver_id(full_name, email)')
        .eq('status', 'pending')
        .order('uploaded_at', ascending: false);

    return List<Map<String, dynamic>>.from(response);
  }

  // ==========================================
  // GET ALL DOCUMENTS WITH FILTERS
  // ==========================================
  Future<List<Map<String, dynamic>>> getAllDocuments({
    String? status,
  }) async {
    var query = _supabase
        .from('driver_documents')
        .select('*, driver:users!driver_id(full_name, email)');

    if (status != null) {
      query = query.eq('status', status);
    }

    final response =
        await query.order('uploaded_at', ascending: false);

    return List<Map<String, dynamic>>.from(response);
  }

  // ==========================================
  // VERIFY DOCUMENT
  // ==========================================
  Future<void> verifyDocument(String documentId) async {
    final user = _supabase.auth.currentUser;
    if (user == null) throw Exception('Not logged in');

    final doc = await _supabase
        .from('driver_documents')
        .select()
        .eq('id', documentId)
        .single();

    final driverId = doc['driver_id'];

    await _supabase
        .from('driver_documents')
        .update({
          'status': 'verified',
          'verified_by': user.id,
          'verified_at': DateTime.now().toIso8601String(),
        })
        .eq('id', documentId);

    await _supabase.from('notifications').insert({
      'user_id': driverId,
      'title': 'Document Verified',
      'message':
          'Your ${doc['document_type']} has been verified. You can now accept rides once all documents are approved.',
    });

    await _checkDriverVerification(driverId);
  }

  // ==========================================
  // REJECT DOCUMENT
  // ==========================================
  Future<void> rejectDocument(
    String documentId,
    String reason,
  ) async {
    final user = _supabase.auth.currentUser;
    if (user == null) throw Exception('Not logged in');

    final doc = await _supabase
        .from('driver_documents')
        .select()
        .eq('id', documentId)
        .single();

    final driverId = doc['driver_id'];

    await _supabase
        .from('driver_documents')
        .update({
          'status': 'rejected',
          'verified_by': user.id,
          'verified_at': DateTime.now().toIso8601String(),
          'rejection_reason': reason,
        })
        .eq('id', documentId);

    await _supabase.from('notifications').insert({
      'user_id': driverId,
      'title': 'Document Rejected',
      'message':
          'Your ${doc['document_type']} was rejected. Reason: $reason. Please re-upload a valid document.',
    });
  }

  // ==========================================
  // CHECK DRIVER VERIFICATION
  // ==========================================
  Future<void> _checkDriverVerification(String driverId) async {
    final docs = await _supabase
        .from('driver_documents')
        .select('status')
        .eq('driver_id', driverId);

    if (docs.isEmpty) return;

    final allVerified =
        docs.every((d) => d['status'] == 'verified');

    if (allVerified) {
      await _supabase
          .from('users')
          .update({'is_verified': true})
          .eq('id', driverId);

      await _supabase.from('notifications').insert({
        'user_id': driverId,
        'title': 'Account Verified! 🎉',
        'message':
            'Congratulations! Your account is now fully verified. You can start accepting rides.',
      });
    }
  }

  // ==========================================
  // GET ALL USERS
  // ==========================================
  Future<List<Map<String, dynamic>>> getAllUsers() async {
    final response = await _supabase
        .from('users')
        .select()
        .order('created_at', ascending: false);

    return List<Map<String, dynamic>>.from(response);
  }

  // ==========================================
  // GET USERS BY ROLE
  // ==========================================
  Future<List<Map<String, dynamic>>> getUsersByRole(
    String role,
  ) async {
    final response = await _supabase
        .from('users')
        .select()
        .eq('role', role)
        .order('created_at', ascending: false);

    return List<Map<String, dynamic>>.from(response);
  }

  // ==========================================
  // SEARCH USERS
  // ==========================================
  Future<List<Map<String, dynamic>>> searchUsers(
    String query,
  ) async {
    final response = await _supabase
        .from('users')
        .select()
        .or('full_name.ilike.%$query%,email.ilike.%$query%')
        .order('created_at', ascending: false);

    return List<Map<String, dynamic>>.from(response);
  }

  // ==========================================
  // GET USER BY ID
  // ==========================================
  Future<Map<String, dynamic>?> getUserById(
    String userId,
  ) async {
    final response = await _supabase
        .from('users')
        .select()
        .eq('id', userId)
        .maybeSingle();

    return response;
  }

  // ==========================================
  // UPDATE USER ROLE
  // ==========================================
  Future<void> updateUserRole(
    String userId,
    String newRole,
  ) async {
    await _supabase
        .from('users')
        .update({'role': newRole})
        .eq('id', userId);

    await _supabase.from('notifications').insert({
      'user_id': userId,
      'title': 'Account Role Updated',
      'message':
          'Your account role has been updated to ${newRole.toUpperCase()}.',
    });
  }

  // ==========================================
  // GET ALL TRIPS WITH FILTERS
  // ==========================================
  Future<List<Map<String, dynamic>>> getAllTrips({
    String? status,
  }) async {
    var query = _supabase
        .from('trips')
        .select(
          '*, student:users!student_id(full_name, email), driver:users!driver_id(full_name)',
        );

    if (status != null) {
      query = query.eq('status', status);
    }

    final response =
        await query.order('created_at', ascending: false);

    return List<Map<String, dynamic>>.from(response);
  }

  // ==========================================
  // GET RECENT ACTIVITY
  // ==========================================
  Future<List<Map<String, dynamic>>> getRecentActivity({
    int limit = 5,
  }) async {
    final trips = await _supabase
        .from('trips')
        .select(
          '*, student:users!student_id(full_name), driver:users!driver_id(full_name)',
        )
        .order('created_at', ascending: false)
        .limit(limit);

    return List<Map<String, dynamic>>.from(trips);
  }
}
