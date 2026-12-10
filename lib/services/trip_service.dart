
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class TripService {
  final SupabaseClient _supabase = Supabase.instance.client;

  String? get _currentUserId => _supabase.auth.currentUser?.id;

  // ==========================================
  // SECURE TRIP NOTIFICATION RPC
  // ==========================================

  Future<void> _sendTripNotification({
    required String tripId,
    required String event,
  }) async {
    try {
      await _supabase.rpc(
        'send_trip_notification',
        params: {
          'p_trip_id': tripId,
          'p_event': event,
        },
      );
    } catch (e) {
      debugPrint('Trip notification RPC error ($event): $e');
      rethrow;
    }
  }

  // ==========================================
  // CREATE TRIP
  // ==========================================

  Future<Map<String, dynamic>> createTrip({
    required String pickupAddress,
    required String destinationAddress,
    required double fare,
    required String vehicleType,
    int passengers = 1,
    double? pickupLat,
    double? pickupLng,
    double? destinationLat,
    double? destinationLng,
    String? postedRideId,
  }) async {
    final studentId = _currentUserId;

    if (studentId == null) {
      throw Exception('Please log in first.');
    }

    if (pickupAddress.trim().isEmpty ||
        destinationAddress.trim().isEmpty) {
      throw Exception('Pickup and destination are required.');
    }

    if (fare < 0) {
      throw Exception('Fare cannot be negative.');
    }

    if (passengers < 1) {
      throw Exception('At least one passenger is required.');
    }

    _validateCoordinates(pickupLat, pickupLng, 'Pickup');
    _validateCoordinates(
      destinationLat,
      destinationLng,
      'Destination',
    );

    final response = await _supabase
        .from('trips')
        .insert({
          'student_id': studentId,
          'pickup_address': pickupAddress.trim(),
          'destination_address': destinationAddress.trim(),
          'pickup_lat': pickupLat,
          'pickup_lng': pickupLng,
          'destination_lat': destinationLat,
          'destination_lng': destinationLng,
          'fare': fare,
          'vehicle_type': vehicleType,
          'passengers': passengers,
          'posted_ride_id': postedRideId,
          'status': 'pending',
        })
        .select()
        .single();

    return Map<String, dynamic>.from(response);
  }

  // ==========================================
  // VALIDATE COORDINATES
  // ==========================================

  void _validateCoordinates(
    double? latitude,
    double? longitude,
    String label,
  ) {
    if ((latitude == null) != (longitude == null)) {
      throw Exception(
        '$label coordinates must both be provided.',
      );
    }

    if (latitude != null &&
        (latitude < -90 || latitude > 90)) {
      throw Exception('Invalid $label latitude.');
    }

    if (longitude != null &&
        (longitude < -180 || longitude > 180)) {
      throw Exception('Invalid $label longitude.');
    }
  }

  // ==========================================
  // ACCEPT TRIP
  // ==========================================

  Future<Map<String, dynamic>> acceptTrip(String tripId) async {
    final driverId = _currentUserId;

    if (driverId == null) {
      throw Exception('Please log in first.');
    }

    final cleanTripId = tripId.trim();

    if (cleanTripId.isEmpty) {
      throw Exception('Invalid ride request.');
    }

    // Execute secure database RPC.
    final response = await _supabase.rpc(
      'accept_trip_request',
      params: {
        'p_trip_id': cleanTripId,
      },
    );

    final trip = Map<String, dynamic>.from(response);

    // The RPC returns "trip_id", while the Active Trip screen
    // expects "id". Normalize the response.
    final returnedTripId =
        trip['id']?.toString() ??
        trip['trip_id']?.toString() ??
        '';

    if (returnedTripId.trim().isEmpty ||
        returnedTripId.trim() != cleanTripId) {
      throw Exception(
        'The accepted trip ID could not be verified.',
      );
    }

    // Make the RPC response compatible with the Active Trip screen.
    trip['id'] = returnedTripId.trim();

    // Verify the assigned driver.
    if (trip['driver_id']?.toString() != driverId) {
      throw Exception(
        'The accepted ride assignment could not be verified.',
      );
    }

    // Notification failure must not make the UI treat
    // a successfully accepted ride as a failed acceptance.
    try {
      await _sendTripNotification(
        tripId: cleanTripId,
        event: 'accepted',
      );
    } catch (e) {
      debugPrint(
        'Ride accepted, but student notification failed: $e',
      );
    }

    return trip;
  }

  // ==========================================
  // CANCEL TRIP
  // ==========================================

  Future<void> cancelTrip(String tripId) async {
    final userId = _currentUserId;

    if (userId == null) {
      throw Exception('Please log in first.');
    }

    final cleanTripId = tripId.trim();

    if (cleanTripId.isEmpty) {
      throw Exception('Invalid ride request.');
    }

    await _supabase.rpc(
      'cancel_trip_request',
      params: {
        'p_trip_id': cleanTripId,
      },
    );
  }

  // ==========================================
  // UPDATE TRIP STATUS
  // ==========================================

  Future<void> updateTripStatus({
    required String tripId,
    required String newStatus,
  }) async {
    final driverId = _currentUserId;

    if (driverId == null) {
      throw Exception('Please log in first.');
    }

    final cleanTripId = tripId.trim();

    if (cleanTripId.isEmpty) {
      throw Exception('Invalid trip ID.');
    }

    final trip = await _supabase
        .from('trips')
        .select('id, student_id, driver_id, status')
        .eq('id', cleanTripId)
        .maybeSingle();

    if (trip == null) {
      throw Exception('Trip not found.');
    }

    if (trip['driver_id']?.toString() != driverId) {
      throw Exception('You are not assigned to this trip.');
    }

    final currentStatus = trip['status']?.toString();

    final allowedTransitions = <String, List<String>>{
      'accepted': ['arrived', 'ongoing'],
      'arrived': ['ongoing'],
      'ongoing': ['completed'],
    };

    if (!(allowedTransitions[currentStatus] ?? [])
        .contains(newStatus)) {
      throw Exception(
        'Invalid trip status transition: '
        '$currentStatus → $newStatus',
      );
    }

    final updates = <String, dynamic>{
      'status': newStatus,
    };

    if (newStatus == 'arrived') {
      updates['pickup_arrived'] = true;
    }

    if (newStatus == 'completed') {
      updates['completed_at'] =
          DateTime.now().toUtc().toIso8601String();
    }

    final response = await _supabase
        .from('trips')
        .update(updates)
        .eq('id', cleanTripId)
        .eq('driver_id', driverId)
        .eq('status', currentStatus!)
        .select('id');

    if (response.isEmpty) {
      throw Exception(
        'Trip status changed. Please refresh.',
      );
    }

    // Notify the student through the secure RPC.
    try {
      await _sendTripNotification(
        tripId: cleanTripId,
        event: newStatus,
      );
    } catch (e) {
      debugPrint(
        'Trip status updated, but notification failed: $e',
      );
    }
  }

  // ==========================================
  // GET PENDING TRIPS
  // ==========================================

  Future<List<Map<String, dynamic>>> getPendingTrips() async {
    final userId = _currentUserId;

    if (userId == null) return [];

    final response = await _supabase
        .from('trips')
        .select('''
          *,
          posted_ride:posted_rides!posted_ride_id(
            id,
            driver_id,
            pickup_address,
            destination_address,
            departure_time,
            available_seats,
            fare,
            vehicle_type,
            status
          )
        ''')
        .eq('status', 'pending')
        .order('created_at', ascending: false);

    final trips = List<Map<String, dynamic>>.from(response);

    return trips.where((trip) {
      final postedRide = trip['posted_ride'];

      if (postedRide == null) return true;

      return postedRide['driver_id']?.toString() == userId;
    }).toList();
  }

  // ==========================================
  // GET STUDENT TRIPS
  // ==========================================

  Future<List<Map<String, dynamic>>> getStudentTrips() async {
    final userId = _currentUserId;

    if (userId == null) return [];

    final response = await _supabase
        .from('trips')
        .select()
        .eq('student_id', userId)
        .order('created_at', ascending: false);

    return List<Map<String, dynamic>>.from(response);
  }

  // ==========================================
  // GET DRIVER TRIPS
  // ==========================================

  Future<List<Map<String, dynamic>>> getDriverTrips() async {
    final userId = _currentUserId;

    if (userId == null) return [];

    final response = await _supabase
        .from('trips')
        .select()
        .eq('driver_id', userId)
        .order('created_at', ascending: false);

    return List<Map<String, dynamic>>.from(response);
  }

  // ==========================================
  // GET ACTIVE TRIP
  // ==========================================

  Future<Map<String, dynamic>?> getActiveTrip() async {
    final userId = _currentUserId;

    if (userId == null) return null;

    final response = await _supabase
        .from('trips')
        .select()
        .or('student_id.eq.$userId,driver_id.eq.$userId')
        .inFilter('status', [
          'accepted',
          'arrived',
          'ongoing',
        ])
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();

    if (response == null) return null;

    return Map<String, dynamic>.from(response);
  }
}
