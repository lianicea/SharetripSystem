
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:geolocator/geolocator.dart';

import '../core/constants/app_colors.dart';
import 'chat_screen.dart';

class StudentTrackTripScreen extends StatefulWidget {
  final Map<String, dynamic> trip;

  const StudentTrackTripScreen({
    super.key,
    required this.trip,
  });

  @override
  State<StudentTrackTripScreen> createState() =>
      _StudentTrackTripScreenState();
}

class _StudentTrackTripScreenState
    extends State<StudentTrackTripScreen> {
  final SupabaseClient _supabase = Supabase.instance.client;
  final MapController _mapController = MapController();

  Timer? _locationTimer;
  RealtimeChannel? _tripSubscription;

  LatLng? _driverLocation;
  LatLng? _studentLocation;
  LatLng? _pickupLocation;
  LatLng? _destinationLocation;

  bool _isLoading = true;
  bool _isFetchingDriver = false;
  bool _mapReady = false;
  bool _hasCenteredOnDriver = false;

  String _tripStatus = 'accepted';
  String? _locationError;

  String get _tripId => widget.trip['id']?.toString() ?? '';

  String? get _driverId => widget.trip['driver_id']?.toString();

  double? _toDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  bool _validCoordinates(double lat, double lng) {
    return lat >= -90 && lat <= 90 && lng >= -180 && lng <= 180;
  }

  @override
  void initState() {
    super.initState();

    _tripStatus = widget.trip['status']?.toString() ?? 'accepted';

    _loadTripCoordinates();
    _initializeTracking();
  }

  void _loadTripCoordinates() {
    final pickupLat = _toDouble(widget.trip['pickup_lat']);
    final pickupLng = _toDouble(widget.trip['pickup_lng']);
    final destinationLat =
        _toDouble(widget.trip['destination_lat']);
    final destinationLng =
        _toDouble(widget.trip['destination_lng']);

    if (pickupLat != null &&
        pickupLng != null &&
        _validCoordinates(pickupLat, pickupLng)) {
      _pickupLocation = LatLng(pickupLat, pickupLng);
    }

    if (destinationLat != null &&
        destinationLng != null &&
        _validCoordinates(destinationLat, destinationLng)) {
      _destinationLocation =
          LatLng(destinationLat, destinationLng);
    }
  }

  Future<void> _initializeTracking() async {
    await Future.wait([
      _loadStudentLocation(),
      _fetchDriverLocation(),
    ]);

    if (!mounted) return;

    setState(() => _isLoading = false);

    _listenToTripUpdates();

    if (_tripStatus != 'completed' &&
        _tripStatus != 'cancelled') {
      _startLocationPolling();
    }
  }

  Future<void> _loadStudentLocation() async {
    try {
      final serviceEnabled =
          await Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        _locationError = 'Please turn on your device location.';
        return;
      }

      LocationPermission permission =
          await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        _locationError = 'Location permission was denied.';
        return;
      }

      if (permission == LocationPermission.deniedForever) {
        _locationError =
            'Location permission is permanently denied.';
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      if (!mounted) return;

      setState(() {
        _studentLocation = LatLng(
          position.latitude,
          position.longitude,
        );
        _locationError = null;
      });
    } catch (e) {
      debugPrint('Student location error: $e');
      _locationError = 'Unable to get your current location.';
    }
  }

  void _startLocationPolling() {
    _locationTimer?.cancel();

    _fetchDriverLocation();

    _locationTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) {
        if (_tripStatus == 'completed' ||
            _tripStatus == 'cancelled') {
          _locationTimer?.cancel();
          return;
        }

        _fetchDriverLocation();
      },
    );
  }

  Future<void> _fetchDriverLocation() async {
    if (_isFetchingDriver) return;

    final driverId = _driverId;

    if (driverId == null || driverId.isEmpty) return;

    _isFetchingDriver = true;

    try {
      final driver = await _supabase
          .from('users')
          .select('current_lat, current_lng')
          .eq('id', driverId)
          .maybeSingle();

      if (driver == null) return;

      final latitude = _toDouble(driver['current_lat']);
      final longitude = _toDouble(driver['current_lng']);

      if (latitude == null || longitude == null) return;
      if (!_validCoordinates(latitude, longitude)) return;

      if (!mounted) return;

      final location = LatLng(latitude, longitude);

      setState(() {
        _driverLocation = location;
      });

      if (!_hasCenteredOnDriver && _mapReady) {
        _hasCenteredOnDriver = true;
        _mapController.move(location, 16);
      }
    } catch (e) {
      debugPrint('Driver location fetch error: $e');
    } finally {
      _isFetchingDriver = false;
    }
  }

  void _listenToTripUpdates() {
    if (_tripId.isEmpty) return;

    _tripSubscription = _supabase
        .channel('student_trip_$_tripId')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'trips',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: _tripId,
          ),
          callback: (payload) {
            final updatedTrip = payload.newRecord;
            final newStatus =
                updatedTrip['status']?.toString();

            if (!mounted || newStatus == null) return;

            final pickupLat =
                _toDouble(updatedTrip['pickup_lat']);
            final pickupLng =
                _toDouble(updatedTrip['pickup_lng']);
            final destinationLat =
                _toDouble(updatedTrip['destination_lat']);
            final destinationLng =
                _toDouble(updatedTrip['destination_lng']);

            setState(() {
              _tripStatus = newStatus;

              if (pickupLat != null &&
                  pickupLng != null &&
                  _validCoordinates(pickupLat, pickupLng)) {
                _pickupLocation =
                    LatLng(pickupLat, pickupLng);
              }

              if (destinationLat != null &&
                  destinationLng != null &&
                  _validCoordinates(
                    destinationLat,
                    destinationLng,
                  )) {
                _destinationLocation =
                    LatLng(destinationLat, destinationLng);
              }
            });

            if (newStatus == 'completed' ||
                newStatus == 'cancelled') {
              _locationTimer?.cancel();
            } else if (_locationTimer == null ||
                !_locationTimer!.isActive) {
              _startLocationPolling();
            }
          },
        )
        .subscribe();
  }

  Future<void> _refreshTracking() async {
    await Future.wait([
      _loadStudentLocation(),
      _fetchDriverLocation(),
    ]);

    if (mounted) {
      setState(() {});
    }
  }

  void _openChat() {
    if (_driverId == null || _driverId!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No driver has been assigned yet.'),
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          tripId: _tripId,
          otherUserName: 'Your Driver',
        ),
      ),
    );
  }

  @override
  void dispose() {
    _locationTimer?.cancel();

    if (_tripSubscription != null) {
      _supabase.removeChannel(_tripSubscription!);
    }

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mapCenter = _pickupLocation ??
        _studentLocation ??
        const LatLng(14.2667, 121.1167);

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: _buildMap(mapCenter),
            ),
            _buildBottomPanel(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final statusColor = _getStatusColor(_tripStatus);

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: const BoxDecoration(
        color: AppColors.headerNavy,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(30),
          bottomRight: Radius.circular(30),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _tripStatus.toUpperCase(),
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Track Driver',
            style: TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${widget.trip['pickup_address'] ?? 'Pickup'} → '
            '${widget.trip['destination_address'] ?? 'Destination'}',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.7),
              fontSize: 13,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildMap(LatLng center) {
    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: center,
            initialZoom: 15,
            onMapReady: () {
              _mapReady = true;

              if (_driverLocation != null &&
                  !_hasCenteredOnDriver) {
                _hasCenteredOnDriver = true;
                _mapController.move(_driverLocation!, 16);
              }
            },
          ),
          children: [
            TileLayer(
              urlTemplate:
                  'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.example.sharetrip',
            ),
            if (_pickupLocation != null &&
                _destinationLocation != null)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: [
                      _pickupLocation!,
                      _destinationLocation!,
                    ],
                    strokeWidth: 5,
                    color: AppColors.primaryPurple,
                    borderStrokeWidth: 2,
                    borderColor: Colors.white,
                  ),
                ],
              ),
            MarkerLayer(
              markers: [
                if (_pickupLocation != null)
                  Marker(
                    point: _pickupLocation!,
                    width: 45,
                    height: 45,
                    child: const Icon(
                      Icons.location_on,
                      color: Colors.blue,
                      size: 40,
                    ),
                  ),
                if (_destinationLocation != null)
                  Marker(
                    point: _destinationLocation!,
                    width: 45,
                    height: 45,
                    child: const Icon(
                      Icons.flag,
                      color: Color(0xFF1B8A5A),
                      size: 38,
                    ),
                  ),
                if (_studentLocation != null)
                  Marker(
                    point: _studentLocation!,
                    width: 42,
                    height: 42,
                    child: const Icon(
                      Icons.person_pin_circle,
                      color: Colors.orange,
                      size: 38,
                    ),
                  ),
                if (_driverLocation != null)
                  Marker(
                    point: _driverLocation!,
                    width: 48,
                    height: 48,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.primaryPurple,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white,
                          width: 2,
                        ),
                      ),
                      child: const Icon(
                        Icons.motorcycle,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        Positioned(
          right: 16,
          top: 16,
          child: FloatingActionButton.small(
            heroTag: 'student_refresh_tracking',
            backgroundColor: Colors.white,
            foregroundColor: AppColors.primaryPurple,
            onPressed: _refreshTracking,
            child: const Icon(Icons.refresh),
          ),
        ),
        if (_isLoading)
          Container(
            color: Colors.black.withValues(alpha: 0.25),
            child: const Center(
              child: CircularProgressIndicator(
                color: AppColors.primaryPurple,
              ),
            ),
          ),
        if (!_isLoading &&
            _pickupLocation == null &&
            _destinationLocation == null)
          Positioned(
            left: 16,
            right: 16,
            top: 16,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Trip map coordinates are not available.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.textDark,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildBottomPanel() {
    final hasDriver = _driverLocation != null;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 15,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: const Color(0xFFF0F1FF),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.person,
                  color: AppColors.primaryPurple,
                  size: 28,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Your Driver',
                      style: TextStyle(
                        color: AppColors.textDark,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      _driverStatusText(hasDriver),
                      style: const TextStyle(
                        color: AppColors.textGrey,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: _openChat,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.primaryPurple,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.chat_bubble_outline,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildStatusCard(),
          if (_locationError != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(
                  Icons.info_outline,
                  size: 16,
                  color: Colors.orange,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _locationError!,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textGrey,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    await Geolocator.openAppSettings();
                  },
                  child: const Text('Settings'),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          _buildMapLegend(),
        ],
      ),
    );
  }

  String _driverStatusText(bool hasDriver) {
    switch (_tripStatus) {
      case 'completed':
        return 'Your trip has been completed';
      case 'cancelled':
        return 'This trip was cancelled';
      case 'arrived':
        return 'Driver has arrived at your pickup';
      case 'ongoing':
        return 'Your trip is currently ongoing';
      default:
        return hasDriver
            ? 'Driver location is updating'
            : 'Waiting for driver location...';
    }
  }

  Widget _buildStatusCard() {
    IconData icon;
    String message;

    switch (_tripStatus) {
      case 'accepted':
        icon = Icons.directions_car;
        message = 'Driver is on the way to your pickup';
        break;
      case 'arrived':
        icon = Icons.location_on;
        message = 'Your driver has arrived at the pickup point';
        break;
      case 'ongoing':
        icon = Icons.navigation;
        message = 'Your trip is currently ongoing';
        break;
      case 'completed':
        icon = Icons.check_circle;
        message = 'Your trip has been completed';
        break;
      case 'cancelled':
        icon = Icons.cancel;
        message = 'This trip has been cancelled';
        break;
      default:
        icon = Icons.info_outline;
        message = 'Waiting for trip updates';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F1FF),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color: AppColors.primaryPurple,
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppColors.textDark,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMapLegend() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _legendItem(Colors.blue, 'Pickup'),
        _legendItem(const Color(0xFF1B8A5A), 'Destination'),
        _legendItem(AppColors.primaryPurple, 'Driver'),
        _legendItem(Colors.orange, 'You'),
      ],
    );
  }

  Widget _legendItem(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            color: AppColors.textGrey,
          ),
        ),
      ],
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'accepted':
        return AppColors.primaryPurple;
      case 'arrived':
        return Colors.lightBlueAccent;
      case 'ongoing':
        return const Color(0xFF1B8A5A);
      case 'completed':
        return const Color(0xFF1B8A5A);
      case 'cancelled':
        return Colors.redAccent;
      default:
        return AppColors.textGrey;
    }
  }
}
