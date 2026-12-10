
import 'package:supabase_flutter/supabase_flutter.dart';

class PostedRideService {
  final SupabaseClient _supabase = Supabase.instance.client;

  String? get _currentUserId => _supabase.auth.currentUser?.id;

  // ==========================================
  // POST A RIDE
  // ==========================================

  Future<Map<String, dynamic>> postRide({
    required String pickupAddress,
    required String destinationAddress,
    required DateTime departureTime,
    required int availableSeats,
    required double fare,
    required String vehicleType,
  }) async {
    final userId = _currentUserId;

    if (userId == null) {
      throw Exception('Please log in first.');
    }

    if (pickupAddress.trim().isEmpty ||
        destinationAddress.trim().isEmpty) {
      throw Exception('Pickup and destination are required.');
    }

    if (availableSeats < 1) {
      throw Exception('At least one seat is required.');
    }

    if (fare < 0) {
      throw Exception('Fare cannot be negative.');
    }

    if (!departureTime.isAfter(DateTime.now())) {
      throw Exception('Departure time must be in the future.');
    }

    final response = await _supabase
        .from('posted_rides')
        .insert({
          'driver_id': userId,
          'pickup_address': pickupAddress.trim(),
          'destination_address': destinationAddress.trim(),
          'departure_time': departureTime.toIso8601String(),
          'available_seats': availableSeats,
          'fare': fare,
          'vehicle_type': vehicleType,
          'status': 'active',
        })
        .select()
        .single();

    return Map<String, dynamic>.from(response);
  }

  // ==========================================
  // GET MY POSTED RIDES
  // ==========================================

  Future<List<Map<String, dynamic>>> getMyPostedRides() async {
    final userId = _currentUserId;

    if (userId == null) return [];

    final response = await _supabase
        .from('posted_rides')
        .select()
        .eq('driver_id', userId)
        .order('departure_time', ascending: true);

    return List<Map<String, dynamic>>.from(response);
  }

  // ==========================================
  // GET ACTIVE POSTED RIDES FOR STUDENTS
  // ==========================================

  Future<List<Map<String, dynamic>>> getActivePostedRides() async {
    final response = await _supabase
        .from('posted_rides')
        .select('*, driver:users!driver_id(full_name, rating)')
        .eq('status', 'active')
        .gt('available_seats', 0)
        .gt('departure_time', DateTime.now().toIso8601String())
        .order('departure_time', ascending: true);

    return List<Map<String, dynamic>>.from(response);
  }

  // ==========================================
  // GET POSTED RIDE BY ID
  // ==========================================

  Future<Map<String, dynamic>?> getPostedRideById(
    String rideId,
  ) async {
    final response = await _supabase
        .from('posted_rides')
        .select()
        .eq('id', rideId)
        .maybeSingle();

    if (response == null) return null;

    return Map<String, dynamic>.from(response);
  }

  // ==========================================
  // CANCEL MY POSTED RIDE
  // ==========================================

  Future<void> cancelPostedRide(String rideId) async {
    final userId = _currentUserId;

    if (userId == null) {
      throw Exception('Please log in first.');
    }

    final response = await _supabase
        .from('posted_rides')
        .update({'status': 'cancelled'})
        .eq('id', rideId)
        .eq('driver_id', userId)
        .select('id');

    if (response.isEmpty) {
      throw Exception(
        'Unable to cancel this ride. Please check ownership or ride status.',
      );
    }
  }

  // ==========================================
  // LEGACY SEAT UPDATE
  // Do not use this for student booking.
  // Seat deduction is handled by accept_trip_request.
  // ==========================================

  @Deprecated(
    'Do not manually update seats for bookings. '
    'The database handles seat deduction when a driver accepts.',
  )
  Future<void> updateSeats(String rideId, int newSeats) async {
    if (newSeats < 0) {
      throw Exception('Available seats cannot be negative.');
    }

    final status = newSeats > 0 ? 'active' : 'full';

    await _supabase
        .from('posted_rides')
        .update({
          'available_seats': newSeats,
          'status': status,
        })
        .eq('id', rideId);
  }
}
