import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../core/constants/app_colors.dart';


class CustomMapPreview extends StatefulWidget {
  const CustomMapPreview({super.key});

  @override
  State<CustomMapPreview> createState() => _CustomMapPreviewState();
}

class _CustomMapPreviewState extends State<CustomMapPreview> {
  String _locationText = "Fetching location...";
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _getLocation();
  }

  Future<void> _getLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    // Check if location service is enabled
    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      setState(() {
        _locationText = "Location services disabled";
        _isLoading = false;
      });
      return;
    }

    // Check permission
    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        setState(() {
          _locationText = "Location permission denied";
          _isLoading = false;
        });
        return;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      setState(() {
        _locationText = "Location permissions permanently denied";
        _isLoading = false;
      });
      return;
    }

    // Get position
    Position position = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );

    setState(() {
      // Since walang reverse geocoding API, coordinates muna ang ipapakita
      _locationText = "Lat: ${position.latitude.toStringAsFixed(4)}, Lng: ${position.longitude.toStringAsFixed(4)}";
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 200,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: const Color(0xFFE8F0E8), // Light green background
        border: Border.all(color: Colors.grey.shade300),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // Background roads pattern
          Positioned.fill(
            child: CustomPaint(
              painter: MapPatternPainter(),
            ),
          ),

          // Top Badge (Location text)
          Positioned(
            top: 12,
            left: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 4, offset: const Offset(0, 2)),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.location_on, color: AppColors.primaryPurple, size: 16),
                  const SizedBox(width: 4),
                  Text(
                    _isLoading ? "Loading..." : _locationText,
                    style: const TextStyle(color: AppColors.textDark, fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ),

          // Fake markers para magmukhang map
          Positioned(
            left: 40,
            top: 80,
            child: _buildPin(isStart: true, label: "Bitin Junction"),
          ),
          Positioned(
            right: 40,
            bottom: 40,
            child: _buildPin(isStart: false, label: "Maitim Rotunda"),
          ),

          // Refresh button
          Positioned(
            bottom: 12,
            right: 12,
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _isLoading = true;
                  _locationText = "Fetching location...";
                });
                _getLocation();
              },
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.my_location, color: AppColors.primaryPurple, size: 20),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPin({required bool isStart, required String label}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!isStart) ...[
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
            ),
          ),
          const SizedBox(width: 4),
        ],
        Icon(
          isStart ? Icons.radio_button_checked : Icons.location_on,
          color: isStart ? AppColors.primaryPurple : const Color(0xFF1B8A5A),
          size: 24,
        ),
        if (isStart) ...[
          const SizedBox(width: 4),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ],
    );
  }
}

// Custom painter para sa fake map lines
class MapPatternPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round;

    final path = Path();
    path.moveTo(0, size.height * 0.3);
    path.lineTo(size.width * 0.4, size.height * 0.3);
    path.lineTo(size.width * 0.6, size.height * 0.7);
    path.lineTo(size.width, size.height * 0.7);

    path.moveTo(size.width * 0.3, 0);
    path.lineTo(size.width * 0.3, size.height);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}