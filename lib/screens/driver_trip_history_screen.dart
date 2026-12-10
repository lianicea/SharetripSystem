import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/constants/app_colors.dart';
import '../services/trip_service.dart';

class DriverTripHistoryScreen extends StatefulWidget {
  const DriverTripHistoryScreen({super.key});

  @override
  State<DriverTripHistoryScreen> createState() => _DriverTripHistoryScreenState();
}

class _DriverTripHistoryScreenState extends State<DriverTripHistoryScreen> {
  final TripService _tripService = TripService();
  List<Map<String, dynamic>> _allTrips = [];
  List<Map<String, dynamic>> _filteredTrips = [];
  bool _isLoading = true;
  String _searchQuery = '';
  String _selectedFilter = 'All';

  final List<String> _filters = ['All', 'Completed', 'Cancelled'];

  @override
  void initState() {
    super.initState();
    _loadTrips();
  }

  Future<void> _loadTrips() async {
    try {
      final trips = await _tripService.getDriverTrips();
      
      final historyTrips = trips.where((t) => 
        t['status'] == 'completed' || t['status'] == 'cancelled'
      ).toList();

      if (mounted) {
        setState(() {
          _allTrips = historyTrips;
          _filteredTrips = historyTrips;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('❌ Error loading trips: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _applyFilters() {
    setState(() {
      _filteredTrips = _allTrips.where((trip) {
        final pickup = (trip['pickup_address'] ?? '').toString().toLowerCase();
        final destination = (trip['destination_address'] ?? '').toString().toLowerCase();
        final vehicle = (trip['vehicle_type'] ?? '').toString().toLowerCase();
        final query = _searchQuery.toLowerCase();

        final matchesSearch = pickup.contains(query) || destination.contains(query) || vehicle.contains(query);

        bool matchesCategory = true;
        if (_selectedFilter == 'Completed') matchesCategory = trip['status'] == 'completed';
        if (_selectedFilter == 'Cancelled') matchesCategory = trip['status'] == 'cancelled';

        return matchesSearch && matchesCategory;
      }).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),
      body: Column(
        children: [
          // HEADER
          Container(
            width: double.infinity,
            padding: const EdgeInsets.only(top: 50, left: 24, right: 24, bottom: 24),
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
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    width: 40, height: 40,
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), shape: BoxShape.circle),
                    child: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
                  ),
                ),
                const SizedBox(height: 20),
                const Text('Trip History', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text('Your previous driver trips', style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 13)),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // SEARCH & FILTERS
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.inputBorder),
                  ),
                  child: TextField(
                    onChanged: (value) {
                      _searchQuery = value;
                      _applyFilters();
                    },
                    decoration: const InputDecoration(
                      hintText: 'Search trip history...',
                      hintStyle: TextStyle(color: AppColors.textGrey, fontSize: 14),
                      prefixIcon: Icon(Icons.search, color: AppColors.textGrey),
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 36,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: _filters.length,
                    itemBuilder: (context, index) {
                      bool isSelected = _selectedFilter == _filters[index];
                      return Padding(
                        padding: const EdgeInsets.only(right: 8.0),
                        child: GestureDetector(
                          onTap: () {
                            setState(() {
                              _selectedFilter = _filters[index];
                              _applyFilters();
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                            decoration: BoxDecoration(
                              color: isSelected ? AppColors.primaryPurple : Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: isSelected ? AppColors.primaryPurple : AppColors.inputBorder,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                _filters[index],
                                style: TextStyle(
                                  color: isSelected ? Colors.white : AppColors.textDark,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // TRIP LIST
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: AppColors.primaryPurple))
                : _filteredTrips.isEmpty
                    ? const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.history, color: AppColors.textGrey, size: 60),
                            SizedBox(height: 16),
                            Text('No trips found', style: TextStyle(color: AppColors.textGrey, fontSize: 16, fontWeight: FontWeight.bold)),
                            SizedBox(height: 8),
                            Text('Your completed trips will appear here.', style: TextStyle(color: AppColors.textGrey, fontSize: 13)),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        itemCount: _filteredTrips.length,
                        itemBuilder: (context, index) {
                          final trip = _filteredTrips[index];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12.0),
                            child: _buildTripCard(trip),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildTripCard(Map<String, dynamic> trip) {
    final status = trip['status'];
    final isCancelled = status == 'cancelled';
    final statusColor = isCancelled ? const Color(0xFFE53935) : const Color(0xFF1B8A5A);
    final statusBg = isCancelled ? const Color(0xFFFFEBEE) : const Color(0xFFE8F8F0);

    final createdAt = trip['created_at'];
    final dateStr = createdAt != null 
        ? DateTime.parse(createdAt).toLocal().toString().split(' ')[0]
        : 'Unknown date';

    final passengers = trip['passengers'] ?? 1;
    final vehicle = trip['vehicle_type'] ?? 'Vehicle';
    final fare = (trip['fare'] as num?)?.toStringAsFixed(2) ?? '0.00';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 8, offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${trip['pickup_address']} → ${trip['destination_address']}',
                      style: const TextStyle(color: AppColors.textDark, fontSize: 15, fontWeight: FontWeight.bold),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$vehicle · $passengers passenger(s)',
                      style: const TextStyle(color: AppColors.textGrey, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  status.toString().toUpperCase(),
                  style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '₱$fare',
                    style: const TextStyle(color: AppColors.textDark, fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    dateStr,
                    style: const TextStyle(color: AppColors.textGrey, fontSize: 11),
                  ),
                ],
              ),
              GestureDetector(
                onTap: () {
                  _showTripDetails(trip);
                },
                child: const Text(
                  'View Details',
                  style: TextStyle(color: AppColors.primaryPurple, fontSize: 13, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showTripDetails(Map<String, dynamic> trip) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        final fare = (trip['fare'] as num?)?.toStringAsFixed(2) ?? '0.00';
        final status = trip['status'];
        final date = trip['created_at'] != null 
            ? DateTime.parse(trip['created_at']).toLocal().toString().split('.')[0]
            : 'Unknown';

        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40, height: 4,
                  decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 24),
              const Text('Trip Details', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.textDark)),
              const SizedBox(height: 16),
              _buildDetailRow('Status', status.toString().toUpperCase()),
              const Divider(height: 24),
              _buildDetailRow('Pickup', trip['pickup_address'] ?? '-'),
              const Divider(height: 24),
              _buildDetailRow('Destination', trip['destination_address'] ?? '-'),
              const Divider(height: 24),
              _buildDetailRow('Vehicle', trip['vehicle_type'] ?? '-'),
              const Divider(height: 24),
              _buildDetailRow('Passengers', '${trip['passengers'] ?? 1}'),
              const Divider(height: 24),
              _buildDetailRow('Fare', '₱$fare'),
              const Divider(height: 24),
              _buildDetailRow('Date', date),
              const SizedBox(height: 30),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: AppColors.textGrey, fontSize: 13)),
        Flexible(
          child: Text(
            value,
            style: const TextStyle(color: AppColors.textDark, fontSize: 13, fontWeight: FontWeight.bold),
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
  }
}