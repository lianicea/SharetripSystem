import 'package:supabase_flutter/supabase_flutter.dart';

class RatingService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // ==========================================
  // SUBMIT RATING
  // ==========================================
  Future<void> submitRating({
    required String tripId,
    required String ratedUserId,
    required int rating,
    String? comment,
  }) async {
    final user = _supabase.auth.currentUser;
    if (user == null) throw Exception('Not logged in');

    // Save rating
    await _supabase.from('ratings').insert({
      'trip_id': tripId,
      'rater_id': user.id,
      'rated_user_id': ratedUserId,
      'rating': rating,
      'comment': comment,
    });

    // Update user's average rating
    await _updateUserRating(ratedUserId);
  }

  // ==========================================
  // UPDATE AVERAGE RATING
  // ==========================================
  Future<void> _updateUserRating(String userId) async {
    final ratings = await _supabase
        .from('ratings')
        .select('rating')
        .eq('rated_user_id', userId);

    if (ratings.isEmpty) return;

    final total = ratings.fold<int>(0, (sum, r) => sum + (r['rating'] as int));
    final average = total / ratings.length;

    await _supabase.from('users').update({
      'rating': double.parse(average.toStringAsFixed(2)),
    }).eq('id', userId);
  }

  // ==========================================
  // GET USER RATINGS
  // ==========================================
  Future<List<Map<String, dynamic>>> getUserRatings(String userId) async {
    final response = await _supabase
        .from('ratings')
        .select('*, rater:users!rater_id(full_name)')
        .eq('rated_user_id', userId)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(response);
  }

  // ==========================================
  // CHECK IF ALREADY RATED
  // ==========================================
  Future<bool> hasRatedTrip(String tripId) async {
    final user = _supabase.auth.currentUser;
    if (user == null) return false;

    final response = await _supabase
        .from('ratings')
        .select()
        .eq('trip_id', tripId)
        .eq('rater_id', user.id)
        .maybeSingle();
    return response != null;
  }
}