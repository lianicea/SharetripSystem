
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants/app_colors.dart';
import '../widgets/live_map_view.dart';
import '../services/trip_service.dart';
import '../services/posted_ride_service.dart';
import 'driver_active_trip_screen.dart';

class DriverRequestsScreen extends StatefulWidget {
  const DriverRequestsScreen({super.key});

  @override
  State<DriverRequestsScreen> createState() =>
      _DriverRequestsScreenState();
}

class _DriverRequestsScreenState extends State<DriverRequestsScreen> {
  bool _isOnline = true;
  bool _isLoading = true;
  bool _isLoadingPostedRides = true;
  bool _isFetchingTrips = false;
  bool _reloadRequested = false;

  List<Map<String, dynamic>> _pendingTrips = [];
  List<Map<String, dynamic>> _myPostedRides = [];

  final Set<String> _acceptingTripIds = {};
  final Set<String> _rejectingTripIds = {};

  final TripService _tripService = TripService();
  final PostedRideService _postedRideService = PostedRideService();

  RealtimeChannel? _subscription;
  Timer? _refreshTimer;

  String? get _currentDriverId =>
      Supabase.instance.client.auth.currentUser?.id;

  @override
  void initState() {
    super.initState();

    _loadPendingTrips();
    _loadMyPostedRides();
    _listenToNewTrips();
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();

    if (_subscription != null) {
      Supabase.instance.client.removeChannel(_subscription!);
    }

    super.dispose();
  }

  // ==========================================
  // SNACKBAR
  // ==========================================

  void _showMessage(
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
  // LOAD PENDING TRIPS
  // ==========================================

  Future<void> _loadPendingTrips() async {
    if (_isFetchingTrips) {
      _reloadRequested = true;
      return;
    }

    _isFetchingTrips = true;

    try {
      do {
        _reloadRequested = false;

        final trips = await _tripService.getPendingTrips();

        if (!mounted) return;

        // Additional client-side filtering for posted rides.
        // The database/RPC remains the actual security boundary.
        final driverId = _currentDriverId;

        final visibleTrips = trips.where((trip) {
          final postedRide = trip['posted_ride'];

          // Regular ride requests do not have a posted ride.
          if (postedRide == null) {
            return true;
          }

          if (postedRide is! Map) {
            return false;
          }

          return postedRide['driver_id']?.toString() == driverId;
        }).toList();

        setState(() {
          _pendingTrips = visibleTrips;
          _isLoading = false;
        });
      } while (_reloadRequested && mounted);
    } catch (e) {
      debugPrint('Pending trips error: $e');

      if (mounted) {
        setState(() {
          _isLoading = false;
        });

        _showMessage(
          'Unable to load ride requests: $e',
          isError: true,
        );
      }
    } finally {
      _isFetchingTrips = false;
    }
  }

  // ==========================================
  // LOAD MY POSTED RIDES
  // ==========================================

  Future<void> _loadMyPostedRides() async {
    try {
      final rides = await _postedRideService.getMyPostedRides();

      if (!mounted) return;

      setState(() {
        _myPostedRides = rides;
        _isLoadingPostedRides = false;
      });
    } catch (e) {
      debugPrint('Posted rides error: $e');

      if (mounted) {
        setState(() {
          _isLoadingPostedRides = false;
        });
      }
    }
  }

  // ==========================================
  // REFRESH ALL
  // ==========================================

  Future<void> _refreshAll() async {
    await Future.wait([
      _loadPendingTrips(),
      _loadMyPostedRides(),
    ]);
  }

  // ==========================================
  // REALTIME LISTENER
  // ==========================================

  void _listenToNewTrips() {
    _subscription = Supabase.instance.client
        .channel('driver_pending_trips')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'trips',
          callback: (payload) {
            debugPrint('Trip event: ${payload.eventType}');
            _schedulePendingRefresh();
          },
        )
        .subscribe();
  }

  void _schedulePendingRefresh() {
    _refreshTimer?.cancel();

    _refreshTimer = Timer(
      const Duration(milliseconds: 500),
      () {
        if (mounted) {
          _refreshAll();
        }
      },
    );
  }

  // ==========================================
  // ACCEPT TRIP
  // ==========================================

  Future<void> _acceptTrip(String tripId) async {
    final cleanTripId = tripId.trim();

    if (cleanTripId.isEmpty) {
      _showMessage(
        'Invalid ride request.',
        isError: true,
      );
      return;
    }

    if (!_isOnline) {
      _showMessage(
        'You are offline. Go online to accept rides.',
        isError: true,
      );
      return;
    }

    if (_acceptingTripIds.contains(cleanTripId) ||
        _rejectingTripIds.contains(cleanTripId)) {
      return;
    }

    setState(() {
      _acceptingTripIds.add(cleanTripId);
    });

    try {
      // This calls the accept_trip_request RPC.
      // The database verifies ownership and deducts seats atomically.
      final acceptedTrip =
          await _tripService.acceptTrip(cleanTripId);

      if (!mounted) return;

      final trip = Map<String, dynamic>.from(acceptedTrip);

      if (trip['driver_id']?.toString() != _currentDriverId) {
        throw Exception(
          'The accepted ride assignment could not be verified.',
        );
      }

      setState(() {
        _pendingTrips.removeWhere(
          (item) => item['id']?.toString() == cleanTripId,
        );
      });

      await _loadMyPostedRides();

      _showMessage('Ride accepted successfully!');

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => DriverActiveTripScreen(
            trip: trip,
          ),
        ),
      );

      if (!mounted) return;

      await _refreshAll();
    } catch (e) {
      debugPrint('Accept trip error: $e');

      if (mounted) {
        _showMessage(
          'Failed to accept ride: ${e.toString()}',
          isError: true,
        );

        await _refreshAll();
      }
    } finally {
      if (mounted) {
        setState(() {
          _acceptingTripIds.remove(cleanTripId);
        });
      }
    }
  }

  // ==========================================
  // REJECT TRIP
  // ==========================================

  Future<void> _rejectTrip(String tripId) async {
    final cleanTripId = tripId.trim();

    if (cleanTripId.isEmpty) {
      _showMessage(
        'Invalid ride request.',
        isError: true,
      );
      return;
    }

    if (_rejectingTripIds.contains(cleanTripId) ||
        _acceptingTripIds.contains(cleanTripId)) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Reject ride request?'),
          content: const Text(
            'Are you sure you want to reject this booking request? '
            'The student will no longer be able to book this request.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Keep request'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              child: const Text('Reject'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _rejectingTripIds.add(cleanTripId);
    });

    try {
      // Database verifies the driver and posted ride ownership.
      await Supabase.instance.client.rpc(
        'reject_trip_request',
        params: {
          'p_trip_id': cleanTripId,
        },
      );

      if (!mounted) return;

      setState(() {
        _pendingTrips.removeWhere(
          (trip) => trip['id']?.toString() == cleanTripId,
        );
      });

      _showMessage('Ride request rejected.');

      await _refreshAll();
    } catch (e) {
      debugPrint('Reject trip error: $e');

      if (mounted) {
        _showMessage(
          'Failed to reject request: ${e.toString()}',
          isError: true,
        );

        await _refreshAll();
      }
    } finally {
      if (mounted) {
        setState(() {
          _rejectingTripIds.remove(cleanTripId);
        });
      }
    }
  }

  // ==========================================
  // BUILD
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _refreshAll,
      color: AppColors.primaryPurple,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          children: [
            // HEADER
            Container(
              width: double.infinity,
              padding: const EdgeInsets.only(
                top: 50,
                left: 24,
                right: 24,
                bottom: 24,
              ),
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
                      Switch(
                        value: _isOnline,
                        onChanged: (value) {
                          setState(() {
                            _isOnline = value;
                          });
                        },
                        activeThumbColor: Colors.white,
                        activeTrackColor: const Color(0xFF1B8A5A),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Driver Dispatch',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _isOnline
                        ? 'Online · Receiving ride requests'
                        : 'Offline · Request acceptance disabled',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.7),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // MAP
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'View your location and ride routes.',
                    style: TextStyle(
                      color: AppColors.textGrey,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const LiveMapView(height: 200),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // PENDING REQUESTS
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Pending Requests',
                        style: TextStyle(
                          color: AppColors.textDark,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      IconButton(
                        onPressed: _refreshAll,
                        icon: const Icon(Icons.refresh),
                        tooltip: 'Refresh requests',
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  if (_isLoading)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(
                          color: AppColors.primaryPurple,
                        ),
                      ),
                    )
                  else if (_pendingTrips.isEmpty)
                    _buildEmptyRequests()
                  else
                    ..._pendingTrips.map(
                      (trip) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _buildTripCard(trip),
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // MY POSTED RIDES
            _buildMyPostedRidesSection(),

            const SizedBox(height: 24),

            // INFO CARDS
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                children: [
                  _buildInfoCard(
                    title: 'Eco meter · estimates',
                    content:
                        'No assigned route yet. Fuel savings are not measured in this demo.',
                  ),
                  const SizedBox(height: 16),
                  _buildInfoCard(
                    title: 'Your rating · —',
                    content: 'Rating history',
                    isExpansion: true,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // EMPTY REQUESTS
  // ==========================================

  Widget _buildEmptyRequests() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Column(
        children: [
          Icon(
            Icons.inbox_outlined,
            color: AppColors.textGrey,
            size: 40,
          ),
          SizedBox(height: 8),
          Text(
            'No pending requests',
            style: TextStyle(
              color: AppColors.textGrey,
              fontSize: 14,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'New booking requests will appear here.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textGrey,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // MY POSTED RIDES
  // ==========================================

  Widget _buildMyPostedRidesSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'My Posted Rides',
                style: TextStyle(
                  color: AppColors.textDark,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              IconButton(
                onPressed: _loadMyPostedRides,
                icon: const Icon(Icons.refresh),
                tooltip: 'Refresh posted rides',
              ),
            ],
          ),
          const SizedBox(height: 12),

          if (_isLoadingPostedRides)
            const Center(
              child: CircularProgressIndicator(
                color: AppColors.primaryPurple,
              ),
            )
          else if (_myPostedRides.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Text(
                'You have no posted rides yet.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textGrey,
                  fontSize: 13,
                ),
              ),
            )
          else
            ..._myPostedRides.map(_buildPostedRideItem),
        ],
      ),
    );
  }

  Widget _buildPostedRideItem(Map<String, dynamic> ride) {
    final status = ride['status']?.toString() ?? 'unknown';
    final isActive = status == 'active';

    final fareValue = ride['fare'];
    final fare = fareValue is num
        ? fareValue.toDouble()
        : double.tryParse(fareValue?.toString() ?? '') ?? 0;

    final seats = ride['available_seats'] ?? 0;

    final departureTime = DateTime.tryParse(
      ride['departure_time']?.toString() ?? '',
    )?.toLocal();

    final departureLabel = departureTime == null
        ? 'Schedule unavailable'
        : '${departureTime.month}/${departureTime.day}/${departureTime.year} '
            '${departureTime.hour.toString().padLeft(2, '0')}:'
            '${departureTime.minute.toString().padLeft(2, '0')}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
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
            Text(
              '${ride['pickup_address']} → ${ride['destination_address']}',
              style: const TextStyle(
                color: AppColors.textDark,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              departureLabel,
              style: const TextStyle(
                color: AppColors.textGrey,
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '$seats seats · ₱${fare.toStringAsFixed(2)}',
                  style: const TextStyle(
                    color: AppColors.textGrey,
                    fontSize: 11,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isActive
                        ? const Color(0xFFE8F8F0)
                        : const Color(0xFFF0F1F5),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    status.toUpperCase(),
                    style: TextStyle(
                      color: isActive
                          ? const Color(0xFF1B8A5A)
                          : AppColors.textGrey,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // TRIP REQUEST CARD
  // ==========================================

  Widget _buildTripCard(Map<String, dynamic> trip) {
    final tripId = trip['id']?.toString() ?? '';

    final isAccepting = _acceptingTripIds.contains(tripId);
    final isRejecting = _rejectingTripIds.contains(tripId);
    final isProcessing = isAccepting || isRejecting;

    final fareValue = trip['fare'];
    final fare = fareValue is num
        ? fareValue.toDouble()
        : double.tryParse(fareValue?.toString() ?? '') ?? 0;

    final passengers = trip['passengers'] ?? 1;

    final postedRide = trip['posted_ride'];
    final isPostedRide = postedRide is Map;

    final vehicle = trip['vehicle_type'] ?? 'Vehicle';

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
                  Icons.route,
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
                      isPostedRide
                          ? 'Posted ride booking'
                          : 'Ride request',
                      style: const TextStyle(
                        color: AppColors.textDark,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$vehicle · $passengers passenger(s)',
                      style: const TextStyle(
                        color: AppColors.textGrey,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (isPostedRide)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0F1FF),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'YOUR RIDE',
                    style: TextStyle(
                      color: AppColors.primaryPurple,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),

          const SizedBox(height: 14),

          _buildRouteLine(
            Icons.trip_origin,
            trip['pickup_address']?.toString() ?? 'Pickup unavailable',
          ),

          const SizedBox(height: 8),

          _buildRouteLine(
            Icons.location_on,
            trip['destination_address']?.toString() ??
                'Destination unavailable',
          ),

          const SizedBox(height: 12),

          if (isPostedRide) ...[
            const Divider(),
            Row(
              children: [
                const Icon(
                  Icons.event_seat,
                  size: 15,
                  color: AppColors.textGrey,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${postedRide['available_seats'] ?? 0} seats currently available',
                    style: const TextStyle(
                      color: AppColors.textGrey,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '₱${fare.toStringAsFixed(2)}',
                style: const TextStyle(
                  color: AppColors.textDark,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                'Pending',
                style: TextStyle(
                  color: Colors.orange.shade800,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: isProcessing || tripId.isEmpty
                      ? null
                      : () => _rejectTrip(tripId),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red.shade700,
                    side: BorderSide(
                      color: Colors.red.shade300,
                    ),
                    disabledForegroundColor: Colors.grey,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: isRejecting
                      ? const SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          'Reject',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: (!_isOnline ||
                          isProcessing ||
                          tripId.isEmpty)
                      ? null
                      : () => _acceptTrip(tripId),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryPurple,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: Colors.grey.shade300,
                    disabledForegroundColor: Colors.grey.shade600,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: isAccepting
                      ? const SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          _isOnline ? 'Accept' : 'Offline',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRouteLine(
    IconData icon,
    String text,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 16,
          color: AppColors.primaryPurple,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: AppColors.textDark,
              fontSize: 12,
            ),
          ),
        ),
      ],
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
