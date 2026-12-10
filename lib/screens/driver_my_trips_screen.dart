
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants/app_colors.dart';
import '../services/trip_service.dart';
import 'chat_screen.dart';
import 'driver_active_trip_screen.dart';

class DriverMyTripsScreen extends StatefulWidget {
  const DriverMyTripsScreen({super.key});

  @override
  State<DriverMyTripsScreen> createState() =>
      _DriverMyTripsScreenState();
}

class _DriverMyTripsScreenState extends State<DriverMyTripsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  final TripService _tripService = TripService();

  List<Map<String, dynamic>> _allTrips = [];

  bool _isLoading = true;

  RealtimeChannel? _subscription;

  @override
  void initState() {
    super.initState();

    _tabController = TabController(length: 3, vsync: this);

    _loadTrips();
    _listenToUpdates();
  }

  @override
  void dispose() {
    if (_subscription != null) {
      Supabase.instance.client.removeChannel(_subscription!);
    }

    _tabController.dispose();

    super.dispose();
  }

  // ==========================================
  // LOAD TRIPS
  // ==========================================
  Future<void> _loadTrips() async {
    try {
      final trips = await _tripService.getDriverTrips();

      if (!mounted) return;

      setState(() {
        _allTrips = trips;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Load driver trips error: $e');

      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // ==========================================
  // REALTIME UPDATES
  // ==========================================
  void _listenToUpdates() {
    final user = Supabase.instance.client.auth.currentUser;

    if (user == null) return;

    _subscription = Supabase.instance.client
        .channel('driver_trips')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'trips',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'driver_id',
            value: user.id,
          ),
          callback: (payload) => _loadTrips(),
        )
        .subscribe();
  }

  // ==========================================
  // TRIP FILTERS
  // ==========================================
  List<Map<String, dynamic>> get _currentTrips =>
      _allTrips.where((t) {
        return t['status'] == 'accepted' ||
            t['status'] == 'arrived' ||
            t['status'] == 'ongoing';
      }).toList();

  List<Map<String, dynamic>> get _pendingTrips =>
      _allTrips.where((t) => t['status'] == 'pending').toList();

  List<Map<String, dynamic>> get _pastTrips =>
      _allTrips.where((t) {
        return t['status'] == 'completed' ||
            t['status'] == 'cancelled';
      }).toList();

  // ==========================================
  // BUILD SCREEN
  // ==========================================
  @override
  Widget build(BuildContext context) {
    return Column(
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
              const Text(
                'My Trips',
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
        ),

        const SizedBox(height: 20),

        // TAB BAR
        Padding(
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
        ),

        const SizedBox(height: 20),

        // TAB CONTENT
        Expanded(
          child: _isLoading
              ? const Center(
                  child: CircularProgressIndicator(
                    color: AppColors.primaryPurple,
                  ),
                )
              : TabBarView(
                  controller: _tabController,
                  children: [
                    _buildTabContent(
                      _currentTrips,
                      'No current trips',
                      'Accepted trips will appear here.',
                      showActions: true,
                      showChat: true,
                    ),
                    _buildTabContent(
                      _pendingTrips,
                      'No pending requests',
                      'New student requests will appear here.',
                    ),
                    _buildTabContent(
                      _pastTrips,
                      'No past trips',
                      'Completed trips will appear here.',
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  // ==========================================
  // TAB CONTENT
  // ==========================================
  Widget _buildTabContent(
    List<Map<String, dynamic>> trips,
    String emptyTitle,
    String emptySubtitle, {
    bool showActions = false,
    bool showChat = false,
  }) {
    if (trips.isEmpty) {
      return SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: _buildEmptyState(emptyTitle, emptySubtitle),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      itemCount: trips.length,
      itemBuilder: (context, index) {
        final trip = trips[index];

        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _buildTripCard(
            trip,
            showActions: showActions,
            showChat: showChat,
          ),
        );
      },
    );
  }

  // ==========================================
  // TRIP CARD
  // ==========================================
  Widget _buildTripCard(
    Map<String, dynamic> trip, {
    bool showActions = false,
    bool showChat = false,
  }) {
    final status = trip['status'];

    final statusColor = status == 'completed'
        ? const Color(0xFF1B8A5A)
        : status == 'cancelled'
            ? const Color(0xFFE53935)
            : AppColors.primaryPurple;

    final statusBg = status == 'completed'
        ? const Color(0xFFE8F8F0)
        : status == 'cancelled'
            ? const Color(0xFFFFEBEE)
            : const Color(0xFFF0F1FF);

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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  '${trip['pickup_address']} → ${trip['destination_address']}',
                  style: const TextStyle(
                    color: AppColors.textDark,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  status.toString().toUpperCase(),
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          Text(
            '${trip['vehicle_type']} · ${trip['passengers']} passenger(s)',
            style: const TextStyle(
              color: AppColors.textGrey,
              fontSize: 12,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            '₱${trip['fare']}',
            style: const TextStyle(
              color: AppColors.textDark,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),

          // CHAT WITH PASSENGER
          if (showChat &&
              trip['student_id'] != null &&
              (status == 'accepted' ||
                  status == 'arrived' ||
                  status == 'ongoing')) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => ChatScreen(
                        tripId: trip['id'].toString(),
                        otherUserName: 'Your Passenger',
                      ),
                    ),
                  );
                },
                icon: const Icon(
                  Icons.chat_bubble_outline,
                  size: 16,
                ),
                label: const Text('Chat with Passenger'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryPurple,
                  side: BorderSide(
                    color: AppColors.primaryPurple.withValues(alpha: 0.5),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
          ],

          // CURRENT TRIP ACTION
          if (showActions &&
              (status == 'accepted' ||
                  status == 'arrived' ||
                  status == 'ongoing')) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 40,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => DriverActiveTripScreen(
                        trip: trip,
                      ),
                    ),
                  ).then((_) => _loadTrips());
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryPurple,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(
                  status == 'accepted'
                      ? 'Navigate to Pickup'
                      : status == 'arrived'
                          ? 'Start Trip'
                          : 'Complete Trip',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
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
  Widget _buildEmptyState(String title, String subtitle) {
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
}
