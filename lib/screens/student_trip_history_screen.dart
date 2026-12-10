import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';

class StudentTripHistoryScreen extends StatefulWidget {
  const StudentTripHistoryScreen({super.key});

  @override
  State<StudentTripHistoryScreen> createState() => _StudentTripHistoryScreenState();
}

class _StudentTripHistoryScreenState extends State<StudentTripHistoryScreen> {
  // Sample data ng Trip History
  final List<Map<String, dynamic>> _allTrips = [
    {'driver': 'Alex Santos', 'vehicle': 'Tricycle · ABC 1234 · Sep 18', 'fare': '₱25', 'status': 'Completed'},
    {'driver': 'Maria Reyes', 'vehicle': 'Honda Click 160 · 1 seat · Sep 18', 'fare': '₱20', 'status': 'Completed'},
    {'driver': 'Carlo Mendoza', 'vehicle': 'School Shuttle · SH-204 · Sep 18', 'fare': '₱30', 'status': 'Completed'},
    {'driver': 'Jessa Dela Cruz', 'vehicle': 'Campus Shuttle · SH-221 · Sep 18', 'fare': '₱35', 'status': 'Completed'},
    {'driver': 'Noel Bautista', 'vehicle': 'Motorstar Tricycle · TRI 051 · Sep 18', 'fare': '₱18', 'status': 'Completed'},
    {'driver': 'Patricia Lim', 'vehicle': 'Honda City · NDL 3478 · Sep 18', 'fare': '₱40', 'status': 'Completed'},
    {'driver': 'Miguel Torres', 'vehicle': 'Yamaha NMAX · 728 QWE · Sep 18', 'fare': '₱30', 'status': 'Cancelled'},
    {'driver': 'Lea Garcia', 'vehicle': 'Campus Shuttle · SH-410 · Sep 18', 'fare': '₱45', 'status': 'Completed'},
  ];

  List<Map<String, dynamic>> _filteredTrips = [];
  String _searchQuery = '';
  int _selectedFilterIndex = 0;
  final List<String> _filters = ['All', 'Completed', 'Cancelled'];

  @override
  void initState() {
    super.initState();
    _filteredTrips = _allTrips; // Initial display
  }

  void _applyFilter() {
    setState(() {
      _filteredTrips = _allTrips.where((trip) {
        // Filter by Search Query
        final matchesSearch = trip['driver'].toString().toLowerCase().contains(_searchQuery.toLowerCase()) ||
            trip['vehicle'].toString().toLowerCase().contains(_searchQuery.toLowerCase());
        
        // Filter by Category
        bool matchesCategory = true;
        if (_selectedFilterIndex == 1) matchesCategory = trip['status'] == 'Completed';
        if (_selectedFilterIndex == 2) matchesCategory = trip['status'] == 'Cancelled';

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
          // ==========================================
          // HEADER
          // ==========================================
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
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Trip History',
                  style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  'Your previous campus rides',
                  style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 13),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // ==========================================
          // SEARCH BAR & FILTERS
          // ==========================================
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              children: [
                // Search Bar
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.inputBorder),
                  ),
                  child: TextField(
                    onChanged: (value) {
                      _searchQuery = value;
                      _applyFilter();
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

                // Filter Chips
                SizedBox(
                  height: 36,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: _filters.length,
                    itemBuilder: (context, index) {
                      bool isSelected = _selectedFilterIndex == index;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8.0),
                        child: GestureDetector(
                          onTap: () {
                            setState(() {
                              _selectedFilterIndex = index;
                              _applyFilter();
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

          // ==========================================
          // TRIP LIST
          // ==========================================
          Expanded(
            child: _filteredTrips.isEmpty
                ? const Center(
                    child: Text('No trips found.', style: TextStyle(color: AppColors.textGrey)),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    itemCount: _filteredTrips.length,
                    itemBuilder: (context, index) {
                      final trip = _filteredTrips[index];
                      bool isCancelled = trip['status'] == 'Cancelled';
                      Color statusColor = isCancelled ? const Color(0xFFE53935) : const Color(0xFF1B8A5A);
                      Color statusBg = isCancelled ? const Color(0xFFFFEBEE) : const Color(0xFFE8F8F0);

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12.0),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 8, offset: const Offset(0, 2)),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Top Row: Name, Status, Fare
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          trip['driver'],
                                          style: const TextStyle(color: AppColors.textDark, fontSize: 15, fontWeight: FontWeight.bold),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          trip['vehicle'],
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
                                      trip['status'],
                                      style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              
                              // Bottom Row: Fare & View Details
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    trip['fare'],
                                    style: const TextStyle(color: AppColors.textDark, fontSize: 16, fontWeight: FontWeight.w800),
                                  ),
                                  GestureDetector(
                                    onTap: () {
                                      // TODO: Navigate to Detail Screen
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
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}