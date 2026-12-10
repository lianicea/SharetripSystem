
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import '../core/constants/app_colors.dart';
import '../widgets/live_map_view.dart';
import '../services/trip_service.dart';
import '../services/posted_ride_service.dart';

class StudentFindRideScreen extends StatefulWidget {
  const StudentFindRideScreen({super.key});

  @override
  State<StudentFindRideScreen> createState() =>
      _StudentFindRideScreenState();
}

class _StudentFindRideScreenState extends State<StudentFindRideScreen> {
  final List<String> _destinations = [
    'Bitin Junction',
    'Maitim Rotunda',
    'Tranca Waiting Shed',
    'Bay Public Market',
    'CMDI Main Campus',
  ];

  final Map<String, Map<String, double>> _fareMatrix = {
    'Bitin': {
      'Maitim Rotunda': 30,
      'Tranca Waiting Shed': 60,
      'Bay Public Market': 80,
      'CMDI Main Campus': 100,
    },
    'Maitim': {
      'Bitin Junction': 30,
      'Tranca Waiting Shed': 40,
      'Bay Public Market': 60,
      'CMDI Main Campus': 80,
    },
    'Tranca': {
      'Bitin Junction': 60,
      'Maitim Rotunda': 40,
      'Bay Public Market': 30,
      'CMDI Main Campus': 60,
    },
    'Bay': {
      'Bitin Junction': 80,
      'Maitim Rotunda': 60,
      'Tranca Waiting Shed': 30,
      'CMDI Main Campus': 50,
    },
  };

  final List<String> _vehicles = [
    'Motorcycle',
    'Tricycle',
  ];

  final List<String> _passengers = [
    '1 · just me',
    '2 · with a friend',
    '3 · small group',
  ];

  final TripService _tripService = TripService();
  final PostedRideService _postedRideService = PostedRideService();

  String? _pickupAddress;
  String? _pickupArea;
  String? _selectedDestination = 'CMDI Main Campus';
  String? _selectedVehicle = 'Motorcycle';
  String? _selectedPassengers = '1 · just me';

  bool _isBooking = false;
  bool _isLoadingLocation = true;
  bool _isLoadingPostedRides = true;

  String? _activeTripId;
  String _bookingStatus = 'pending';
  bool _isPostedRideBooking = false;

  double _currentFare = 0;

  final Set<String> _bookingPostedRideIds = {};

  List<Map<String, dynamic>> _postedRides = [];

  RealtimeChannel? _subscription;
  RealtimeChannel? _postedRidesSubscription;

  @override
  void initState() {
    super.initState();

    _getCurrentLocation();
    _loadPostedRides();
    _listenToPostedRides();
  }

  @override
  void dispose() {
    _subscription?.unsubscribe();
    _postedRidesSubscription?.unsubscribe();
    super.dispose();
  }

  // ==========================================
  // MESSAGE
  // ==========================================

  void _showBookingMessage(
    String message, {
    bool isError = false,
  }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError
              ? Colors.red.shade700
              : const Color(0xFF1B8A5A),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  // ==========================================
  // GET CURRENT LOCATION
  // ==========================================

  Future<void> _getCurrentLocation() async {
    if (!mounted) return;

    setState(() {
      _isLoadingLocation = true;
    });

    try {
      final serviceEnabled =
          await Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        _setLocationError('Location services disabled');
        return;
      }

      LocationPermission permission =
          await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        _setLocationError('Location permission denied');
        return;
      }

      if (permission == LocationPermission.deniedForever) {
        _setLocationError(
          'Location permissions permanently denied',
        );
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      if (!mounted) return;

      await _reverseGeocode(
        position.latitude,
        position.longitude,
      );
    } catch (e) {
      debugPrint('Location error: $e');
      _setLocationError('Failed to get location');
    }
  }

  void _setLocationError(String message) {
    if (!mounted) return;

    setState(() {
      _pickupAddress = message;
      _isLoadingLocation = false;
    });
  }

  // ==========================================
  // REVERSE GEOCODE
  // ==========================================

  Future<void> _reverseGeocode(
    double lat,
    double lng,
  ) async {
    try {
      final url = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse'
        '?format=json'
        '&lat=$lat'
        '&lon=$lng'
        '&zoom=18'
        '&addressdetails=1',
      );

      final response = await http.get(
        url,
        headers: {
          'User-Agent': 'ShareTrip/1.0',
        },
      ).timeout(const Duration(seconds: 15));

      if (!mounted) return;

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        final address =
            data['display_name']?.toString() ??
            'Unknown location';

        final details = Map<String, dynamic>.from(
          data['address'] ?? {},
        );

        final area = _detectArea(details);

        setState(() {
          _pickupAddress = address;
          _pickupArea = area;
          _isLoadingLocation = false;
        });

        _updateFare();
      } else {
        _setLocationError(
          'Lat: ${lat.toStringAsFixed(4)}, '
          'Lng: ${lng.toStringAsFixed(4)}',
        );
      }
    } catch (e) {
      debugPrint('Reverse geocoding error: $e');

      _setLocationError(
        'Lat: ${lat.toStringAsFixed(4)}, '
        'Lng: ${lng.toStringAsFixed(4)}',
      );
    }
  }

  // ==========================================
  // DETECT AREA
  // ==========================================

  String? _detectArea(
    Map<String, dynamic> addressDetails,
  ) {
    final text = json.encode(addressDetails).toLowerCase();

    if (text.contains('bitin')) return 'Bitin';
    if (text.contains('maitim')) return 'Maitim';
    if (text.contains('tranca')) return 'Tranca';
    if (text.contains('cmdi')) return 'CMDI';

    if (text.contains('bay') || text.contains('poblacion')) {
      return 'Bay';
    }

    return 'Bay';
  }

  // ==========================================
  // FARE
  // ==========================================

  void _updateFare() {
    if (_pickupArea == null ||
        _selectedDestination == null) {
      return;
    }

    final fare =
        _fareMatrix[_pickupArea]?[_selectedDestination] ?? 50;

    if (!mounted) return;

    setState(() {
      _currentFare = fare;
    });
  }

  // ==========================================
  // POSTED RIDES
  // ==========================================

  Future<void> _loadPostedRides() async {
    try {
      final rides =
          await _postedRideService.getActivePostedRides();

      if (!mounted) return;

      setState(() {
        _postedRides = rides;
        _isLoadingPostedRides = false;
      });
    } catch (e) {
      debugPrint('Load posted rides error: $e');

      if (!mounted) return;

      setState(() {
        _isLoadingPostedRides = false;
      });
    }
  }

  void _listenToPostedRides() {
    _postedRidesSubscription = Supabase.instance.client
        .channel('student_posted_rides_updates')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'posted_rides',
          callback: (payload) {
            _loadPostedRides();
          },
        )
        .subscribe();
  }

  // ==========================================
  // BOOK POSTED RIDE
  // ==========================================

  Future<void> _bookPostedRide(
    Map<String, dynamic> ride,
  ) async {
    final rideId = ride['id']?.toString();

    final currentUserId =
        Supabase.instance.client.auth.currentUser?.id;

    if (rideId == null || rideId.isEmpty) {
      _showBookingMessage(
        'Invalid posted ride.',
        isError: true,
      );
      return;
    }

    if (currentUserId == null) {
      _showBookingMessage(
        'Please log in first.',
        isError: true,
      );
      return;
    }

    if (_isBooking ||
        _bookingPostedRideIds.contains(rideId)) {
      return;
    }

    final driverId = ride['driver_id']?.toString();

    if (driverId == currentUserId) {
      _showBookingMessage(
        'You cannot book your own posted ride.',
        isError: true,
      );
      return;
    }

    final seats = int.tryParse(
          ride['available_seats']?.toString() ?? '',
        ) ??
        0;

    if (ride['status'] != 'active' || seats < 1) {
      _showBookingMessage(
        'This ride is no longer available.',
        isError: true,
      );

      await _loadPostedRides();
      return;
    }

    setState(() {
      _bookingPostedRideIds.add(rideId);
    });

    try {
      final trip = await _tripService.createTrip(
        pickupAddress: ride['pickup_address'].toString(),
        destinationAddress:
            ride['destination_address'].toString(),
        fare: (ride['fare'] as num).toDouble(),
        vehicleType:
            ride['vehicle_type']?.toString() ?? 'Vehicle',
        passengers: 1,
        postedRideId: rideId,
      );

      if (!mounted) return;

      setState(() {
        _activeTripId = trip['id'].toString();
        _bookingStatus = 'pending';
        _isBooking = true;
        _isPostedRideBooking = true;
      });

      _listenToTripUpdates(_activeTripId!);

      _showBookingMessage(
        'Booking request sent! Waiting for driver acceptance.',
      );

      await _loadPostedRides();
    } catch (e) {
      debugPrint('Posted ride booking error: $e');

      _showBookingMessage(
        'Booking failed: ${e.toString()}',
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _bookingPostedRideIds.remove(rideId);
        });
      }
    }
  }

  // ==========================================
  // REGULAR BOOKING
  // ==========================================

  Future<void> _startBooking() async {
    if (_isBooking) return;

    if (_pickupAddress == null ||
        _pickupAddress!.isEmpty ||
        _pickupAddress == 'Failed to get location' ||
        _pickupAddress == 'Location services disabled' ||
        _pickupAddress!.toLowerCase().contains('permission denied')) {
      _showBookingMessage(
        'Please check your current location and try again.',
        isError: true,
      );
      return;
    }

    if (_selectedDestination == null ||
        _selectedVehicle == null ||
        _selectedPassengers == null) {
      _showBookingMessage(
        'Please complete all booking details.',
        isError: true,
      );
      return;
    }

    setState(() {
      _isBooking = true;
    });

    try {
      final passengerCount =
          int.tryParse(_selectedPassengers!.split(' ')[0]) ?? 1;

      final trip = await _tripService.createTrip(
        pickupAddress: _pickupAddress!,
        destinationAddress: _selectedDestination!,
        fare: _currentFare,
        vehicleType: _selectedVehicle!,
        passengers: passengerCount,
      );

      if (!mounted) return;

      setState(() {
        _activeTripId = trip['id'].toString();
        _bookingStatus = 'pending';
        _isPostedRideBooking = false;
      });

      _listenToTripUpdates(_activeTripId!);

      _showBookingMessage(
        'Ride request sent! Waiting for a driver.',
      );
    } catch (e) {
      debugPrint('Regular booking error: $e');

      if (!mounted) return;

      setState(() {
        _isBooking = false;
        _activeTripId = null;
      });

      _showBookingMessage(
        'Booking failed: ${e.toString()}',
        isError: true,
      );
    }
  }

  // ==========================================
  // TRIP REALTIME
  // ==========================================

  void _listenToTripUpdates(String tripId) {
    _subscription?.unsubscribe();

    _subscription = Supabase.instance.client
        .channel('student_trip_$tripId')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'trips',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: tripId,
          ),
          callback: (payload) {
            final newStatus =
                payload.newRecord['status']?.toString();

            if (!mounted || newStatus == null) return;

            if (newStatus == 'accepted') {
              setState(() {
                _bookingStatus = 'accepted';
              });

              _showBookingMessage(
                'Driver accepted your ride! 🎉',
              );

              _loadPostedRides();
            } else if (newStatus == 'cancelled') {
              setState(() {
                _bookingStatus = 'cancelled';
              });

              _showBookingMessage(
                'Your ride request was cancelled.',
                isError: true,
              );

              _loadPostedRides();
            }
          },
        )
        .subscribe();
  }

  // ==========================================
  // CANCEL BOOKING
  // ==========================================

  Future<void> _cancelBooking() async {
    final tripId = _activeTripId;

    if (tripId == null) return;

    if (_bookingStatus != 'pending') {
      _showBookingMessage(
        'Only pending bookings can be cancelled.',
        isError: true,
      );
      return;
    }

    try {
      await _tripService.cancelTrip(tripId);

      if (!mounted) return;

      setState(() {
        _bookingStatus = 'cancelled';
      });

      _showBookingMessage('Booking cancelled.');

      await _loadPostedRides();
    } catch (e) {
      _showBookingMessage(
        'Unable to cancel booking: $e',
        isError: true,
      );
    }
  }

  void _finishBooking() {
    _subscription?.unsubscribe();

    setState(() {
      _isBooking = false;
      _activeTripId = null;
      _bookingStatus = 'pending';
      _isPostedRideBooking = false;
    });

    _loadPostedRides();
  }

  // ==========================================
  // BUILD
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        children: [
          _buildHeader(),

          const SizedBox(height: 16),

          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: LiveMapView(height: 200),
          ),

          const SizedBox(height: 20),

          _buildPostedRidesSection(),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: _isBooking
                ? _buildBookingStatusCard()
                : _buildFormCard(),
          ),

          const SizedBox(height: 24),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: _buildInfoCard(
              title: 'Your rating · —',
              content: 'Rating history',
              isExpansion: true,
            ),
          ),

          const SizedBox(height: 30),
        ],
      ),
    );
  }

  // ==========================================
  // HEADER
  // ==========================================

  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.only(
        top: 50,
        left: 24,
        right: 24,
        bottom: 24,
      ),
      decoration: const BoxDecoration(
        color: AppColors.headerNavy,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.arrow_back,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Book a Ride',
            style: TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Set your route. We will find your driver.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.7),
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // POSTED RIDES SECTION
  // ==========================================

  Widget _buildPostedRidesSection() {
    if (_isLoadingPostedRides) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(
          child: CircularProgressIndicator(
            color: AppColors.primaryPurple,
          ),
        ),
      );
    }

    if (_postedRides.isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Available Rides',
                style: TextStyle(
                  color: AppColors.textDark,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              TextButton(
                onPressed: _loadPostedRides,
                child: const Text(
                  'Refresh',
                  style: TextStyle(
                    color: AppColors.primaryPurple,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ..._postedRides.map(
            (ride) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _buildPostedRideCard(ride),
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _buildPostedRideCard(
    Map<String, dynamic> ride,
  ) {
    final rideId = ride['id']?.toString() ?? '';

    final driverName =
        ride['driver']?['full_name'] ?? 'Unknown Driver';

    final driverRating =
        ride['driver']?['rating'] ?? 5.0;

    final departureTime = DateTime.tryParse(
      ride['departure_time']?.toString() ?? '',
    )?.toLocal();

    final timeStr = departureTime == null
        ? 'Schedule unavailable'
        : '${departureTime.month}/${departureTime.day} · '
            '${departureTime.hour.toString().padLeft(2, '0')}:'
            '${departureTime.minute.toString().padLeft(2, '0')}';

    final seats = int.tryParse(
          ride['available_seats']?.toString() ?? '',
        ) ??
        0;

    final fare = ride['fare'] is num
        ? (ride['fare'] as num).toDouble()
        : double.tryParse(ride['fare'].toString()) ?? 0;

    final isSubmitting =
        _bookingPostedRideIds.contains(rideId);

    final isOwnRide =
        ride['driver_id']?.toString() ==
        Supabase.instance.client.auth.currentUser?.id;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFF0F1FF),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.directions_car,
                  color: AppColors.primaryPurple,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      driverName.toString(),
                      style: const TextStyle(
                        color: AppColors.textDark,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '⭐ $driverRating · ${ride['vehicle_type'] ?? 'Vehicle'}',
                      style: const TextStyle(
                        color: AppColors.textGrey,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: seats > 0
                      ? const Color(0xFFE8F8F0)
                      : Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$seats seats',
                  style: TextStyle(
                    color: seats > 0
                        ? const Color(0xFF1B8A5A)
                        : Colors.red,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '${ride['pickup_address']} → ${ride['destination_address']}',
            style: const TextStyle(
              color: AppColors.textDark,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              const Icon(
                Icons.access_time,
                color: AppColors.textGrey,
                size: 12,
              ),
              const SizedBox(width: 4),
              Text(
                timeStr,
                style: const TextStyle(
                  color: AppColors.textGrey,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '₱${fare.toStringAsFixed(2)}',
                style: const TextStyle(
                  color: AppColors.primaryPurple,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              ElevatedButton(
                onPressed: (_isBooking ||
                        isSubmitting ||
                        isOwnRide ||
                        seats < 1)
                    ? null
                    : () => _bookPostedRide(ride),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryPurple,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: Colors.grey.shade300,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: isSubmitting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        isOwnRide ? 'Your ride' : 'Book',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================
  // FORM CARD
  // ==========================================

  Widget _buildFormCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildLabel('Pickup address (current location)'),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFFFAFAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.inputBorder,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  _isLoadingLocation
                      ? Icons.location_searching
                      : Icons.location_on,
                  color: AppColors.primaryPurple,
                  size: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _isLoadingLocation
                      ? const Text(
                          'Detecting your location...',
                          style: TextStyle(
                            color: AppColors.textGrey,
                            fontSize: 14,
                          ),
                        )
                      : Text(
                          _pickupAddress ?? 'Unknown location',
                          style: const TextStyle(
                            color: AppColors.textDark,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 2,
                        ),
                ),
                if (!_isLoadingLocation)
                  GestureDetector(
                    onTap: _getCurrentLocation,
                    child: const Icon(
                      Icons.refresh,
                      color: AppColors.primaryPurple,
                      size: 20,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          _buildLabel('Destination'),
          DropdownButtonFormField<String>(
            value: _selectedDestination,
            decoration: _inputDecoration(),
            icon: const Icon(
              Icons.keyboard_arrow_down,
              color: AppColors.textGrey,
            ),
            items: _destinations.map((location) {
              return DropdownMenuItem(
                value: location,
                child: Text(location),
              );
            }).toList(),
            onChanged: (value) {
              setState(() {
                _selectedDestination = value;
              });
              _updateFare();
            },
          ),
          const SizedBox(height: 20),

          _buildLabel('Vehicle'),
          DropdownButtonFormField<String>(
            value: _selectedVehicle,
            decoration: _inputDecoration(),
            icon: const Icon(
              Icons.keyboard_arrow_down,
              color: AppColors.textGrey,
            ),
            items: _vehicles.map((vehicle) {
              return DropdownMenuItem(
                value: vehicle,
                child: Text(vehicle),
              );
            }).toList(),
            onChanged: (value) {
              setState(() {
                _selectedVehicle = value;
              });
            },
          ),
          const SizedBox(height: 20),

          _buildLabel('Passengers'),
          DropdownButtonFormField<String>(
            value: _selectedPassengers,
            decoration: _inputDecoration(),
            icon: const Icon(
              Icons.keyboard_arrow_down,
              color: AppColors.textGrey,
            ),
            items: _passengers.map((passenger) {
              return DropdownMenuItem(
                value: passenger,
                child: Text(passenger),
              );
            }).toList(),
            onChanged: (value) {
              setState(() {
                _selectedPassengers = value;
              });
            },
          ),
          const SizedBox(height: 20),

          Container(
            decoration: BoxDecoration(
              border: Border.all(
                color: AppColors.inputBorder,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Theme(
              data: Theme.of(context).copyWith(
                dividerColor: Colors.transparent,
              ),
              child: ExpansionTile(
                tilePadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                ),
                childrenPadding: const EdgeInsets.all(16),
                title: Text(
                  'Fare estimate · ₱${_currentFare.toStringAsFixed(2)}',
                  style: const TextStyle(
                    color: AppColors.textDark,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                children: [
                  _buildFareRow(
                    'From',
                    _pickupArea ?? 'Unknown',
                  ),
                  _buildFareRow(
                    'To',
                    _selectedDestination ?? 'Select',
                  ),
                  const Divider(),
                  _buildFareRow(
                    'Total',
                    '₱${_currentFare.toStringAsFixed(2)}',
                    isTotal: true,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton(
              onPressed: _currentFare > 0 &&
                      !_isLoadingLocation &&
                      !_isBooking
                  ? _startBooking
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryPurple,
                foregroundColor: Colors.white,
                disabledBackgroundColor: Colors.grey.shade300,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                _isLoadingLocation
                    ? 'Detecting location...'
                    : 'Confirm route · ₱${_currentFare.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // BOOKING STATUS CARD
  // ==========================================

  Widget _buildBookingStatusCard() {
    final isPending = _bookingStatus == 'pending';
    final isAccepted = _bookingStatus == 'accepted';
    final isCancelled = _bookingStatus == 'cancelled';

    final statusText = isAccepted
        ? 'Driver accepted your ride!'
        : isCancelled
            ? 'Booking cancelled'
            : 'Waiting for driver acceptance';

    final statusColor = isAccepted
        ? const Color(0xFF1B8A5A)
        : isCancelled
            ? Colors.red
            : AppColors.primaryPurple;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Booking status',
            style: TextStyle(
              color: AppColors.textDark,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Icon(
                isAccepted
                    ? Icons.check_circle
                    : isCancelled
                        ? Icons.cancel
                        : Icons.hourglass_top,
                color: statusColor,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  statusText,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildBookingDetailRow(
            '$_pickupAddress → $_selectedDestination',
          ),
          const SizedBox(height: 4),
          _buildBookingDetailRow(
            '$_selectedVehicle · '
            '${_selectedPassengers ?? '1 · just me'}',
          ),
          const SizedBox(height: 4),
          _buildBookingDetailRow(
            'Total fare: ₱${_currentFare.toStringAsFixed(2)}',
          ),
          const SizedBox(height: 20),
          if (isPending)
            SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton(
                onPressed: _cancelBooking,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryPurple,
                  side: BorderSide(
                    color: AppColors.primaryPurple.withValues(
                      alpha: 0.5,
                    ),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Cancel booking',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            )
          else
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: _finishBooking,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryPurple,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  isAccepted ? 'Done' : 'Book another ride',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBookingDetailRow(String text) {
    return Text(
      text,
      style: const TextStyle(
        color: AppColors.textGrey,
        fontSize: 13,
        height: 1.5,
      ),
    );
  }

  // ==========================================
  // DECORATION HELPERS
  // ==========================================

  InputDecoration _inputDecoration() {
    return InputDecoration(
      filled: true,
      fillColor: const Color(0xFFFAFAFC),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 14,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(
          color: AppColors.inputBorder,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(
          color: AppColors.primaryPurple,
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
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildFareRow(
    String label,
    String value, {
    bool isTotal = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: isTotal
                  ? AppColors.textDark
                  : AppColors.textGrey,
              fontSize: 13,
              fontWeight:
                  isTotal ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: isTotal
                  ? AppColors.primaryPurple
                  : AppColors.textDark,
              fontSize: 13,
              fontWeight:
                  isTotal ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // INFO CARD
  // ==========================================

  Widget _buildInfoCard({
    required String title,
    required String content,
    bool isExpansion = false,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 16,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: AppColors.textDark,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              if (isExpansion)
                const Icon(
                  Icons.arrow_right,
                  size: 20,
                  color: AppColors.textDark,
                ),
              Expanded(
                child: Text(
                  content,
                  style: const TextStyle(
                    color: AppColors.textGrey,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
