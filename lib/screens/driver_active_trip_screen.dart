
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants/app_colors.dart';
import '../services/trip_service.dart';

class DriverActiveTripScreen extends StatefulWidget {
  final Map<String, dynamic> trip;

  const DriverActiveTripScreen({
    super.key,
    required this.trip,
  });

  @override
  State<DriverActiveTripScreen> createState() =>
      _DriverActiveTripScreenState();
}

class _DriverActiveTripScreenState
    extends State<DriverActiveTripScreen> {
  final SupabaseClient _supabase = Supabase.instance.client;
  final TripService _tripService = TripService();
  final MapController _mapController = MapController();

  StreamSubscription<Position>? _positionSubscription;

  LatLng? _driverLocation;
  LatLng? _pickupLocation;
  LatLng? _destinationLocation;

  String _tripStatus = 'accepted';
  String? _locationMessage;

  bool _isLoading = true;
  bool _isUpdatingStatus = false;
  bool _isSavingLocation = false;
  bool _mapReady = false;
  bool _hasCenteredDriver = false;

  late final String _tripId;

  static final RegExp _uuidPattern = RegExp(
    r'^[0-9a-fA-F]{8}-'
    r'[0-9a-fA-F]{4}-'
    r'[0-9a-fA-F]{4}-'
    r'[0-9a-fA-F]{4}-'
    r'[0-9a-fA-F]{12}$',
  );

  double? _toDouble(dynamic value) {
    if (value == null) return null;

    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(value.toString());
  }

  bool _validCoordinates(double lat, double lng) {
    return lat >= -90 &&
        lat <= 90 &&
        lng >= -180 &&
        lng <= 180;
  }

  bool get _isTerminal {
    return [
      'completed',
      'cancelled',
      'rejected',
    ].contains(_tripStatus);
  }

  bool get _canShareLocation {
    return [
      'accepted',
      'arrived',
      'ongoing',
    ].contains(_tripStatus);
  }

  @override
  void initState() {
    super.initState();

    _tripId = widget.trip['id']?.toString().trim() ?? '';

    _tripStatus =
        widget.trip['status']?.toString() ?? 'accepted';

    _loadTripCoordinates();

    if (!_uuidPattern.hasMatch(_tripId)) {
      _isLoading = false;
      _locationMessage =
          'Invalid trip ID. Please reopen this ride from My Rides.';
    } else if (_canShareLocation) {
      _initializeLocation();
    } else {
      _isLoading = false;
    }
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

  Future<void> _initializeLocation() async {
    try {
      final user = _supabase.auth.currentUser;

      if (user == null) {
        _setLocationMessage(
          'Please log in again to share your location.',
        );
        return;
      }

      final assignedDriverId =
          widget.trip['driver_id']?.toString();

      if (assignedDriverId == null ||
          assignedDriverId != user.id) {
        _setLocationMessage(
          'This trip is not assigned to your driver account.',
        );
        return;
      }

      if (!await Geolocator.isLocationServiceEnabled()) {
        _setLocationMessage(
          'Please turn on your device location.',
        );
        return;
      }

      LocationPermission permission =
          await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _setLocationMessage(
          permission == LocationPermission.deniedForever
              ? 'Location permission is permanently denied. Enable it in Settings.'
              : 'Location permission was denied.',
        );
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      if (!mounted) return;

      await _saveDriverLocation(position);

      if (mounted && _canShareLocation) {
        _startLocationStream();
      }
    } catch (e) {
      debugPrint('Driver location initialization error: $e');

      _setLocationMessage(
        'Unable to start GPS tracking. Please check your connection and location settings.',
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _setLocationMessage(String message) {
    if (!mounted) return;

    setState(() {
      _locationMessage = message;
    });
  }

  void _startLocationStream() {
    if (!_canShareLocation) return;

    _positionSubscription?.cancel();

    _positionSubscription = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
      ),
    ).listen(
      (position) {
        _saveDriverLocation(position);
      },
      onError: (error) {
        debugPrint('Driver GPS stream error: $error');

        _setLocationMessage(
          'GPS tracking encountered an error.',
        );
      },
    );
  }

  Future<void> _saveDriverLocation(Position position) async {
    if (_isSavingLocation || !_canShareLocation) return;

    final user = _supabase.auth.currentUser;

    if (user == null) return;

    if (!_validCoordinates(
      position.latitude,
      position.longitude,
    )) {
      return;
    }

    _isSavingLocation = true;

    final location = LatLng(
      position.latitude,
      position.longitude,
    );

    try {
      await _supabase.from('users').update({
        'current_lat': position.latitude,
        'current_lng': position.longitude,
      }).eq('id', user.id);

      if (!mounted) return;

      setState(() {
        _driverLocation = location;
        _locationMessage = null;
      });

      if (_mapReady && !_hasCenteredDriver) {
        _mapController.move(location, 16);
        _hasCenteredDriver = true;
      }
    } catch (e) {
      debugPrint('Saving driver location failed: $e');

      _setLocationMessage(
        'Unable to share your location. Check your database permissions.',
      );
    } finally {
      _isSavingLocation = false;
    }
  }

  Future<void> _updateStatus(String newStatus) async {
    if (_isUpdatingStatus || _isTerminal) return;

    if (!_uuidPattern.hasMatch(_tripId)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Invalid trip ID. Please reopen this ride.',
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isUpdatingStatus = true;
    });

    try {
      await _tripService.updateTripStatus(
        tripId: _tripId,
        newStatus: newStatus,
      );

      if (!mounted) return;

      setState(() {
        _tripStatus = newStatus;
      });

      if (_isTerminal) {
        await _stopLocationStream();
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Trip status updated to ${newStatus.toUpperCase()}.',
          ),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      debugPrint('Trip status update error: $e');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Unable to update trip status: $e',
          ),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isUpdatingStatus = false;
        });
      }
    }
  }

  Future<void> _stopLocationStream() async {
    await _positionSubscription?.cancel();
    _positionSubscription = null;
  }

  Future<void> _openLocationSettings() async {
    await Geolocator.openAppSettings();
  }

  @override
  void dispose() {
    _positionSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final center = _driverLocation ??
        _pickupLocation ??
        const LatLng(14.2667, 121.1167);

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: _buildMap(center),
            ),
            _buildBottomPanel(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final color = _getStatusColor(_tripStatus);

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: const BoxDecoration(
        color: AppColors.headerNavy,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(28),
          bottomRight: Radius.circular(28),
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
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _tripStatus.toUpperCase(),
                  style: TextStyle(
                    color: color,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Active Trip',
            style: TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            '${widget.trip['pickup_address'] ?? 'Pickup'} → ${widget.trip['destination_address'] ?? 'Destination'}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.75),
              fontSize: 13,
            ),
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
                  !_hasCenteredDriver) {
                _mapController.move(_driverLocation!, 16);
                _hasCenteredDriver = true;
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
                    width: 42,
                    height: 42,
                    child: const Icon(
                      Icons.location_on,
                      color: Colors.blue,
                      size: 40,
                    ),
                  ),
                if (_destinationLocation != null)
                  Marker(
                    point: _destinationLocation!,
                    width: 42,
                    height: 42,
                    child: const Icon(
                      Icons.flag,
                      color: Color(0xFF1B8A5A),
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
                        size: 27,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        Positioned(
          right: 14,
          top: 14,
          child: FloatingActionButton.small(
            heroTag: 'driver_center_map',
            backgroundColor: Colors.white,
            foregroundColor: AppColors.primaryPurple,
            onPressed: () {
              if (_mapReady && _driverLocation != null) {
                _mapController.move(_driverLocation!, 16);
              }
            },
            child: const Icon(Icons.my_location),
          ),
        ),
        if (_isLoading)
          Container(
            color: Colors.black.withValues(alpha: 0.2),
            child: const Center(
              child: CircularProgressIndicator(
                color: AppColors.primaryPurple,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildBottomPanel() {
    final passengers = widget.trip['passengers'] ?? 1;

    final vehicle =
        widget.trip['vehicle_type']?.toString() ?? 'Motorcycle';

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
              const Icon(
                Icons.people_alt_outlined,
                color: AppColors.primaryPurple,
              ),
              const SizedBox(width: 8),
              Text(
                '$passengers passenger(s)',
                style: const TextStyle(
                  color: AppColors.textDark,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              const Icon(
                Icons.two_wheeler,
                color: AppColors.primaryPurple,
              ),
              const SizedBox(width: 6),
              Text(
                vehicle,
                style: const TextStyle(
                  color: AppColors.textDark,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (_locationMessage != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF4E5),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.location_off,
                    color: Colors.orange,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _locationMessage!,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  TextButton(
                    onPressed: _openLocationSettings,
                    child: const Text('Settings'),
                  ),
                ],
              ),
            ),
          _buildStatusButton(),
        ],
      ),
    );
  }

  Widget _buildStatusButton() {
    String? nextStatus;
    String buttonText;

    switch (_tripStatus) {
      case 'accepted':
        nextStatus = 'arrived';
        buttonText = 'I Have Arrived';
        break;

      case 'arrived':
        nextStatus = 'ongoing';
        buttonText = 'Start Trip';
        break;

      case 'ongoing':
        nextStatus = 'completed';
        buttonText = 'Complete Trip';
        break;

      case 'completed':
        buttonText = 'Trip Completed';
        break;

      case 'cancelled':
        buttonText = 'Trip Cancelled';
        break;

      case 'rejected':
        buttonText = 'Trip Rejected';
        break;

      default:
        buttonText = 'Trip Unavailable';
    }

    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: nextStatus == null || _isUpdatingStatus
            ? null
            : () => _updateStatus(nextStatus!),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primaryPurple,
          foregroundColor: Colors.white,
          disabledBackgroundColor: Colors.grey.shade300,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: _isUpdatingStatus
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Text(
                buttonText,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'accepted':
        return AppColors.primaryPurple;

      case 'arrived':
        return Colors.lightBlueAccent;

      case 'ongoing':
      case 'completed':
        return const Color(0xFF1B8A5A);

      case 'cancelled':
      case 'rejected':
        return Colors.redAccent;

      default:
        return AppColors.textGrey;
    }
  }
}
