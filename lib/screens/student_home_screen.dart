import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/constants/app_colors.dart';
import '../widgets/live_map_view.dart';
import '../services/user_service.dart';
import '../services/trip_service.dart';
import 'student_find_ride_screen.dart';
import 'student_my_rides_screen.dart';
import 'student_notifications_screen.dart';
import 'student_profile_screen.dart';


class StudentHomeScreen extends StatefulWidget {
  const StudentHomeScreen({super.key});

  @override
  State<StudentHomeScreen> createState() => _StudentHomeScreenState();
}

class _StudentHomeScreenState extends State<StudentHomeScreen> {
  int _currentIndex = 0;
  Map<String, dynamic>? _userProfile;
  Map<String, dynamic>? _activeTrip;
  int _unreadNotifications = 0;
  bool _isLoading = true;
  final UserService _userService = UserService();
  final TripService _tripService = TripService();
  RealtimeChannel? _subscription;

  @override
  void initState() {
    super.initState();
    _loadData();
    _listenToUpdates();
  }

  @override
  void dispose() {
    _subscription?.unsubscribe();
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      final profile = await _userService.getCurrentUserProfile();
      final activeTrip = await _tripService.getActiveTrip();
      final unreadCount = await _getUnreadNotificationCount();
      
      if (mounted) {
        setState(() {
          _userProfile = profile;
          _activeTrip = activeTrip;
          _unreadNotifications = unreadCount;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<int> _getUnreadNotificationCount() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return 0;

    final response = await Supabase.instance.client
        .from('notifications')
        .select()
        .eq('user_id', user.id)
        .eq('is_read', false);
    return (response as List).length;
  }

  void _listenToUpdates() {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;

    _subscription = Supabase.instance.client
        .channel('student_home_updates')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'trips',
          callback: (payload) => _loadData(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: user.id,
          ),
          callback: (payload) => _loadData(),
        )
        .subscribe();
  }

  void _switchTab(int index) {
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),
      body: SafeArea(
        bottom: false,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator(color: AppColors.primaryPurple))
            : IndexedStack(
                index: _currentIndex,
                children: [
                  HomeTabContent(
                    userProfile: _userProfile,
                    activeTrip: _activeTrip,
                    onSwitchTab: _switchTab,
                    onRefresh: _loadData,
                  ),
                  const StudentFindRideScreen(),
                  StudentMyRidesScreen(onBookRide: () => _switchTab(1)),
                  const StudentNotificationsScreen(),
                  StudentProfileScreen(userProfile: _userProfile),
                ],
              ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: _switchTab,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: AppColors.primaryPurple,
        unselectedItemColor: Colors.grey,
        showUnselectedLabels: true,
        selectedFontSize: 10,
        unselectedFontSize: 10,
        items: [
          const BottomNavigationBarItem(icon: Icon(Icons.home_outlined), activeIcon: Icon(Icons.home), label: 'Home'),
          const BottomNavigationBarItem(icon: Icon(Icons.search), label: 'Find Ride'),
          const BottomNavigationBarItem(icon: Icon(Icons.route_outlined), label: 'My Rides'),
          BottomNavigationBarItem(
            icon: Stack(
              children: [
                const Icon(Icons.notifications_none),
                if (_unreadNotifications > 0)
                  Positioned(
                    right: 0, top: 0,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                      constraints: const BoxConstraints(minWidth: 14, minHeight: 14),
                      child: Text(
                        _unreadNotifications > 9 ? '9+' : '$_unreadNotifications',
                        style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
              ],
            ),
            label: 'Notifications',
          ),
          const BottomNavigationBarItem(icon: Icon(Icons.person_outline), label: 'Profile'),
        ],
      ),
    );
  }
}

// ==========================================
// HOME TAB CONTENT (Dynamic)
// ==========================================
class HomeTabContent extends StatelessWidget {
  final Map<String, dynamic>? userProfile;
  final Map<String, dynamic>? activeTrip;
  final Function(int) onSwitchTab;
  final VoidCallback onRefresh;

  const HomeTabContent({
    super.key,
    this.userProfile,
    this.activeTrip,
    required this.onSwitchTab,
    required this.onRefresh,
  });

  String get _firstName {
    final fullName = userProfile?['full_name'] ?? 'Student';
    return fullName.split(' ').first;
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        children: [
          // HEADER
          Container(
            width: double.infinity,
            padding: const EdgeInsets.only(top: 20, left: 24, right: 24, bottom: 24),
            decoration: const BoxDecoration(
              color: AppColors.headerDark,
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
                    Text(
                      'Good morning, $_firstName',
                      style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        'STUDENT',
                        style: TextStyle(color: Colors.white70, fontSize: 9, fontWeight: FontWeight.bold, letterSpacing: 1.0),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Where are you going today?',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 13),
                ),
                const SizedBox(height: 20),
                const LiveMapView(height: 140),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity, height: 48,
                  child: ElevatedButton(
                    onPressed: () => onSwitchTab(1),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryPurple,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Set pickup & destination', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // ACTION CARDS (Functional Navigation)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              children: [
                Expanded(
                  child: _buildActionCard(
                    icon: Icons.search,
                    title: 'Find a Ride',
                    subtitle: 'Automatic matching',
                    iconColor: Colors.blue,
                    onTap: () => onSwitchTab(1),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildActionCard(
                    icon: Icons.route_outlined,
                    title: 'My Rides',
                    subtitle: 'Current & upcoming',
                    iconColor: Colors.purple,
                    onTap: () => onSwitchTab(2),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              children: [
                Expanded(
                  child: _buildActionCard(
                    icon: Icons.favorite_border,
                    title: 'Saved Places',
                    subtitle: 'Frequent destinations',
                    iconColor: Colors.pink,
                    onTap: () {
                      Navigator.pushNamed(context, '/saved_places');
                    },
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildActionCard(
                    icon: Icons.history,
                    title: 'Ride History',
                    subtitle: 'Previous rides',
                    iconColor: Colors.orange,
                    onTap: () {
                      Navigator.pushNamed(context, '/trip_history');
                    },
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // CURRENT RIDE (Dynamic)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: _buildCurrentRideCard(context),
          ),

          const SizedBox(height: 24),

          // RECOMMENDED ROUTES
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Recommended Routes', style: TextStyle(color: AppColors.textDark, fontSize: 18, fontWeight: FontWeight.w800)),
                    TextButton(
                      onPressed: () => onSwitchTab(1),
                      child: const Text('View all', style: TextStyle(color: AppColors.primaryPurple, fontSize: 12, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _buildRouteItem('Bitin → CMDI', 'Most popular · ~15 min', () => onSwitchTab(1)),
                _buildRouteItem('Maitim → CMDI', 'Morning commute · ~20 min', () => onSwitchTab(1)),
                _buildRouteItem('CMDI → Tranca', 'Afternoon return · ~15 min', () => onSwitchTab(1)),
                _buildRouteItem('Tranca → CMDI', 'Direct route · ~18 min', () => onSwitchTab(1)),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // SAFETY BANNER
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: const Color(0xFFE8F8F0), borderRadius: BorderRadius.circular(16)),
              child: Row(
                children: [
                  const Icon(Icons.security, color: Color(0xFF1B8A5A), size: 28),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Your Safety Matters', style: TextStyle(color: AppColors.textDark, fontSize: 14, fontWeight: FontWeight.bold)),
                        SizedBox(height: 2),
                        Text('Explore verified rides and emergency tools.', style: TextStyle(color: AppColors.textGrey, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  Widget _buildCurrentRideCard(BuildContext context) {
    final hasActiveTrip = activeTrip != null;
    final status = activeTrip?['status'] ?? '';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.headerNavy,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('CURRENT RIDE', style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.0)),
              if (hasActiveTrip)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: const Color(0xFF1B8A5A).withValues(alpha: 0.2), borderRadius: BorderRadius.circular(8)),
                  child: Text(status.toUpperCase(), style: const TextStyle(color: Color(0xFF1B8A5A), fontSize: 9, fontWeight: FontWeight.bold)),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            hasActiveTrip
                ? '${activeTrip!['pickup_address']} → ${activeTrip!['destination_address']}'
                : 'No booking yet',
            style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          if (hasActiveTrip) ...[
            const SizedBox(height: 8),
            Text(
              '${activeTrip!['vehicle_type']} · ${activeTrip!['passengers']} passenger(s) · ₱${activeTrip!['fare']}',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 12),
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity, height: 48,
            child: ElevatedButton(
              onPressed: hasActiveTrip ? () => onSwitchTab(2) : () => onSwitchTab(1),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryPurple,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: Text(
                hasActiveTrip ? 'View Trip Details' : 'Plan a trip',
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 4))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: iconColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(color: AppColors.textDark, fontSize: 14, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(subtitle, style: const TextStyle(color: AppColors.textGrey, fontSize: 11)),
          ],
        ),
      ),
    );
  }

  Widget _buildRouteItem(String title, String subtitle, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 8, offset: const Offset(0, 2))],
          ),
          child: Row(
            children: [
              Container(
                width: 40, height: 40,
                decoration: BoxDecoration(color: const Color(0xFFF0F1FF), borderRadius: BorderRadius.circular(10)),
                child: const Icon(Icons.route, color: AppColors.primaryPurple, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(color: AppColors.textDark, fontSize: 14, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 2),
                    Text(subtitle, style: const TextStyle(color: AppColors.textGrey, fontSize: 11)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.textGrey, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}