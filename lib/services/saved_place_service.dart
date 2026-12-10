import 'package:supabase_flutter/supabase_flutter.dart';

class SavedPlaceService {
  final SupabaseClient _supabase = Supabase.instance.client;

  Future<List<Map<String, dynamic>>> getSavedPlaces() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return [];

    final response = await _supabase
        .from('saved_places')
        .select()
        .eq('user_id', user.id)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(response);
  }

  Future<void> addSavedPlace({
    required String label,
    required String address,
    double? latitude,
    double? longitude,
  }) async {
    final user = _supabase.auth.currentUser;
    if (user == null) throw Exception('Not logged in');

    await _supabase.from('saved_places').insert({
      'user_id': user.id,
      'label': label,
      'address': address,
      'latitude': latitude,
      'longitude': longitude,
    });
  }

  Future<void> deleteSavedPlace(String id) async {
    await _supabase.from('saved_places').delete().eq('id', id);
  }
}