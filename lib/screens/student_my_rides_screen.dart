
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants/app_colors.dart';
import '../services/trip_service.dart';
import '../services/rating_service.dart';
import '../widgets/rating_dialog.dart';
import 'chat_screen.dart';
import 'student_track_trip_screen.dart';

class StudentMyRidesScreen extends StatefulWidget {
  final VoidCallback onBookRide;

  const StudentMyRidesScreen({
    super.key,
    required this.onBookRide,
  });

  @override
  State<StudentMyRidesScreen> createState() =>
      _StudentMyRidesScreenState();
}

class _StudentMyRidesScreenState extends State<StudentMyRidesScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  final TripService _tripService = TripService();
  final RatingService _ratingService = RatingService();
  final SupabaseClient _supabase = Supabase.instance.client;

  List<Map<String, dynamic>> _allTrips = [];

  bool _isLoading = true;
  bool _isFetching = false;
  bool _refreshQueued = false;

  String? _errorMessage;

  RealtimeChannel? _subscription;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();

    _tabController = TabController(
      length: 3,
      vsync: this,
    );

    _loadTrips();
    _listenToTripUpdates();
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();

    if (_subscription != null) {
      _supabase.removeChannel(_subscription!);
    }

    _tabController.dispose();

    super.dispose();
  }

  // ==========================================
  // REALTIME TRIP LISTENER
  // ==========================================

  void _listenToTripUpdates() {
    final user = _supabase.auth.currentUser;

    if (user == null) return;

    _subscription = _supabase
        .channel('student_trips_${user.id}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'trips',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'student_id',
            value: user.id,
          ),
          callback: (payload) {
            debugPrint(
              'Student trip update: ${payload.eventType}',
            );

            _scheduleRefresh();
          },
        )
        .subscribe();
  }

  // ==========================================
  // DEBOUNCED REFRESH
  // ==========================================

  void _scheduleRefresh() {
    _refreshTimer?.cancel();

    _refreshTimer = Timer(
      const Duration(milliseconds: 500),
      () {
        if (mounted) {
          _loadTrips();
        }
      },
    );
  }

  // ==========================================
  // LOAD STUDENT TRIPS
  // ==========================================

  Future<void> _loadTrips() async {
    if (!mounted) return;

    if (_isFetching) {
      _refreshQueued = true;
      return;
    }

    _isFetching = true;

    try {
      final trips = await _tripService.getStudentTrips();

      if (!mounted) return;

      setState(() {
        _allTrips = trips;
        _errorMessage = null;
        _isLoading = false;
      });

      debugPrint('Student trips loaded: ${trips.length}');
    } catch (e) {
      debugPrint('Error loading student trips: $e');

      if (!mounted) return;

      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    } finally {
      _isFetching = false;

      if (mounted && _refreshQueued) {
        _refreshQueued = false;
        _scheduleRefresh();
      }
    }
  }

  Future<void> _refreshTrips() async {
    await _loadTrips();
  }

  // ==========================================
  // TRIP FILTERS
  // ==========================================

  List<Map<String, dynamic>> get _currentTrips {
    return _allTrips.where((trip) {
      final status = trip['status']?.toString();

      return status == 'accepted' ||
          status == 'arrived' ||
          status == 'ongoing';
    }).toList();
  }

  List<Map<String, dynamic>> get _pendingTrips {
    return _allTrips.where((trip) {
      return trip['status']?.toString() == 'pending';
    }).toList();
  }

  List<Map<String, dynamic>> get _pastTrips {
    return _allTrips.where((trip) {
      final status = trip['status']?.toString();

      return status == 'completed' ||
          status == 'cancelled' ||
          status == 'rejected';
    }).toList();
  }

  // ==========================================
  // STATUS DISPLAY
  // ==========================================

  String _statusLabel(String status) {
    switch (status) {
      case 'pending':
        return 'PENDING';
      case 'accepted':
        return 'ACCEPTED';
      case 'arrived':
        return 'DRIVER ARRIVED';
      case 'ongoing':
        return 'ONGOING';
      case 'completed':
        return 'COMPLETED';
      case 'cancelled':
        return 'CANCELLED';
      case 'rejected':
        return 'DECLINED BY DRIVER';
      default:
        return status.toUpperCase().replaceAll('_', ' ');
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'completed':
      case 'accepted':
        return const Color(0xFF1B8A5A);
      case 'rejected':
      case 'cancelled':
        return const Color(0xFFE53935);
      case 'pending':
        return Colors.orange.shade800;
      case 'arrived':
      case 'ongoing':
        return AppColors.primaryPurple;
      default:
        return AppColors.textGrey;
    }
  }

  Color _statusBackground(String status) {
    switch (status) {
      case 'completed':
      case 'accepted':
        return const Color(0xFFE8F8F0);
      case 'rejected':
      case 'cancelled':
        return const Color(0xFFFFEBEE);
      case 'pending':
        return const Color(0xFFFFF4E5);
      case 'arrived':
      case 'ongoing':
        return const Color(0xFFF0F1FF);
      default:
        return const Color(0xFFF0F1F5);
    }
  }

  // ==========================================
  // RATING
  // ==========================================

  Future<void> _showRatingDialog(
    Map<String, dynamic> trip,
  ) async {
    final driverId = trip['driver_id'];

    if (driverId == null) {
      _showMessage('No driver is assigned to this trip.');
      return;
    }

    try {
      final hasRated = await _ratingService.hasRatedTrip(
        trip['id'],
      );

      if (!mounted) return;

      if (hasRated) {
        _showMessage('You have already rated this trip.');
        return;
      }

      await showDialog(
        context: context,
        builder: (dialogContext) {
          return RatingDialog(
            tripId: trip['id'],
            ratedUserId: driverId,
            ratedUserName: 'your driver',
          );
        },
      );

      if (mounted) {
        _loadTrips();
      }
    } catch (e) {
      _showMessage('Unable to open rating: $e');
    }
  }

  // ==========================================
  // SNACKBAR
  // ==========================================

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  // ==========================================
  // MAIN UI
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _buildHeader(),
        const SizedBox(height: 20),
        _buildTabBar(),
        const SizedBox(height: 20),
        Expanded(
          child: _buildTabBody(),
        ),
      ],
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
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(30),
          bottomRight: Radius.circular(30),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'My Rides',
            style: TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Current rides, pending requests, and trip history',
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
  // TAB BAR
  // ==========================================

  Widget _buildTabBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          color: const Color(0xFFF0F1F5),
          borderRadius: BorderRadius.circular(12),
        ),
        child: TabBar(
          controller: _tabController,
          indicator: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          indicatorSize: TabBarIndicatorSize.tab,
          indicatorPadding: const EdgeInsets.all(4),
          labelColor: AppColors.primaryPurple,
          unselectedLabelColor: AppColors.textGrey,
          labelStyle: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 13,
          ),
          unselectedLabelStyle: const TextStyle(
            fontWeight: FontWeight.w500,
            fontSize: 13,
          ),
          dividerColor: Colors.transparent,
          tabs: const [
            Tab(text: 'Current'),
            Tab(text: 'Pending'),
            Tab(text: 'Past'),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // TAB BODY
  // ==========================================

  Widget _buildTabBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          color: AppColors.primaryPurple,
        ),
      );
    }

    if (_errorMessage != null && _allTrips.isEmpty) {
      return _buildErrorState();
    }

    return Column(
      children: [
        if (_errorMessage != null) _buildErrorBanner(),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildTabContent(
                _currentTrips,
                'No current trips',
                'Accepted trips will appear here.',
              ),
              _buildTabContent(
                _pendingTrips,
                'No pending requests',
                'Bookings waiting for a driver will appear here.',
              ),
              _buildTabContent(
                _pastTrips,
                'No past trips',
                'Completed, rejected, or cancelled trips will appear here.',
                showRating: true,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ==========================================
  // ERROR STATE
  // ==========================================

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              color: AppColors.textGrey,
              size: 48,
            ),
            const SizedBox(height: 12),
            const Text(
              'Unable to load your rides',
              style: TextStyle(
                color: AppColors.textDark,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage ?? 'Please check your connection.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textGrey,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _loadTrips,
              icon: const Icon(Icons.refresh),
              label: const Text('Try Again'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryPurple,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorBanner() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(24, 0, 24, 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFEBEE),
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Row(
        children: [
          Icon(
            Icons.warning_amber_rounded,
            color: Colors.red,
            size: 18,
          ),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Unable to refresh. Showing previously loaded rides.',
              style: TextStyle(
                color: Colors.red,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // TAB CONTENT
  // ==========================================

  Widget _buildTabContent(
    List<Map<String, dynamic>> trips,
    String emptyTitle,
    String emptySubtitle, {
    bool showRating = false,
  }) {
    return RefreshIndicator(
      color: AppColors.primaryPurple,
      onRefresh: _refreshTrips,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        children: [
          if (trips.isEmpty)
            _buildEmptyState(
              emptyTitle,
              emptySubtitle,
            )
          else
            ...trips.map(
              (trip) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _buildTripCard(
                  trip,
                  showRating: showRating,
                ),
              ),
            ),

          const SizedBox(height: 20),
          _buildBookRideButton(),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  // ==========================================
  // TRIP CARD
  // ==========================================

  Widget _buildTripCard(
    Map<String, dynamic> trip, {
    bool showRating = false,
  }) {
    final status = trip['status']?.toString() ?? 'unknown';

    final statusColor = _statusColor(status);
    final statusBg = _statusBackground(status);

    final pickup =
        trip['pickup_address']?.toString() ?? 'Pickup';

    final destination =
        trip['destination_address']?.toString() ?? 'Destination';

    final vehicleType =
        trip['vehicle_type']?.toString() ?? 'Vehicle';

    final passengers =
        trip['passengers']?.toString() ?? '1';

    final hasDriver = trip['driver_id'] != null;

    final isActive = status == 'accepted' ||
        status == 'arrived' ||
        status == 'ongoing';

    final fareValue = trip['fare'];
    final fare = fareValue is num
        ? fareValue.toDouble()
        : double.tryParse(fareValue?.toString() ?? '') ?? 0;

    final departure = DateTime.tryParse(
      trip['created_at']?.toString() ?? '',
    )?.toLocal();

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
          // ROUTE AND STATUS
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  '$pickup → $destination',
                  style: const TextStyle(
                    color: AppColors.textDark,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                constraints: const BoxConstraints(maxWidth: 125),
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _statusLabel(status),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // VEHICLE DETAILS
          Row(
            children: [
              const Icon(
                Icons.directions_car_outlined,
                color: AppColors.textGrey,
                size: 15,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '$vehicleType · $passengers passenger(s)',
                  style: const TextStyle(
                    color: AppColors.textGrey,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 6),

          Row(
            children: [
              const Icon(
                Icons.payments_outlined,
                color: AppColors.textGrey,
                size: 15,
              ),
              const SizedBox(width: 6),
              Text(
                '₱${fare.toStringAsFixed(2)}',
                style: const TextStyle(
                  color: AppColors.textGrey,
                  fontSize: 12,
                ),
              ),
            ],
          ),

          if (departure != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(
                  Icons.calendar_today_outlined,
                  color: AppColors.textGrey,
                  size: 14,
                ),
                const SizedBox(width: 6),
                Text(
                  '${departure.month}/${departure.day}/${departure.year}',
                  style: const TextStyle(
                    color: AppColors.textGrey,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ],

          // REJECTED MESSAGE
          if (status == 'rejected') ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFEBEE),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline,
                    color: Color(0xFFE53935),
                    size: 17,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'The driver declined this booking request. '
                      'You can book another ride.',
                      style: TextStyle(
                        color: Color(0xFFC62828),
                        fontSize: 11,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // CANCELLED MESSAGE
          if (status == 'cancelled') ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFEBEE),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                'This booking has been cancelled.',
                style: TextStyle(
                  color: Color(0xFFC62828),
                  fontSize: 11,
                ),
              ),
            ),
          ],

          // TRACK DRIVER AND CHAT
          if (hasDriver && isActive) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) {
                            return StudentTrackTripScreen(
                              trip: trip,
                            );
                          },
                        ),
                      );
                    },
                    icon: const Icon(
                      Icons.map_outlined,
                      size: 16,
                    ),
                    label: const Text('Track Driver'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryPurple,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 44,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0F1FF),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: IconButton(
                    tooltip: 'Chat with driver',
                    icon: const Icon(
                      Icons.chat_bubble_outline,
                      color: AppColors.primaryPurple,
                      size: 20,
                    ),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) {
                            return ChatScreen(
                              tripId: trip['id'],
                              otherUserName: 'Your Driver',
                            );
                          },
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ],

          // RATE DRIVER
          if (showRating &&
              status == 'completed' &&
              hasDriver) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 40,
              child: OutlinedButton.icon(
                onPressed: () => _showRatingDialog(trip),
                icon: const Icon(
                  Icons.star_outline,
                  size: 18,
                ),
                label: const Text(
                  'Rate Driver',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryPurple,
                  side: const BorderSide(
                    color: AppColors.primaryPurple,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ==========================================
  // EMPTY STATE
  // ==========================================

  Widget _buildEmptyState(
    String title,
    String subtitle,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        vertical: 40,
        horizontal: 24,
      ),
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
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: const Color(0xFFF0F1FF),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(
              Icons.route_outlined,
              color: AppColors.primaryPurple,
              size: 32,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            title,
            style: const TextStyle(
              color: AppColors.textDark,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textGrey,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // BOOK RIDE BUTTON
  // ==========================================

  Widget _buildBookRideButton() {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        onPressed: widget.onBookRide,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primaryPurple,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: const Text(
          'Book a ride',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
