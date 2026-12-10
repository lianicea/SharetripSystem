import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../widgets/custom_textfield.dart';
import '../services/posted_ride_service.dart';

class PostRideScreen extends StatefulWidget {
  const PostRideScreen({super.key});

  @override
  State<PostRideScreen> createState() => _PostRideScreenState();
}

class _PostRideScreenState extends State<PostRideScreen> {
  final TextEditingController _pickupController = TextEditingController();
  final TextEditingController _destinationController = TextEditingController();
  final TextEditingController _fareController = TextEditingController();
  final TextEditingController _seatsController = TextEditingController(text: '4');

  DateTime _departureTime = DateTime.now().add(const Duration(hours: 1));
  String _selectedVehicle = 'Motorcycle';
  bool _isLoading = false;
  final PostedRideService _postedRideService = PostedRideService();

  final List<String> _vehicles = ['Motorcycle', 'Tricycle'];

  @override
  void dispose() {
    _pickupController.dispose();
    _destinationController.dispose();
    _fareController.dispose();
    _seatsController.dispose();
    super.dispose();
  }

  Future<void> _pickDepartureTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _departureTime,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );

    if (date == null) return;

    if (!mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_departureTime),
    );

    if (time == null) return;

    setState(() {
      _departureTime = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    });
  }

  Future<void> _postRide() async {
    if (_pickupController.text.isEmpty ||
        _destinationController.text.isEmpty ||
        _fareController.text.isEmpty ||
        _seatsController.text.isEmpty) {
      _showError('Please fill in all fields.');
      return;
    }

    if (_departureTime.isBefore(DateTime.now())) {
      _showError('Departure time must be in the future.');
      return;
    }

    setState(() => _isLoading = true);

    try {
      await _postedRideService.postRide(
        pickupAddress: _pickupController.text.trim(),
        destinationAddress: _destinationController.text.trim(),
        departureTime: _departureTime,
        availableSeats: int.tryParse(_seatsController.text) ?? 4,
        fare: double.tryParse(_fareController.text) ?? 0,
        vehicleType: _selectedVehicle,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ride posted successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) _showError('Failed: ${e.toString()}');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  String get _formattedTime {
    final hour = _departureTime.hour.toString().padLeft(2, '0');
    final minute = _departureTime.minute.toString().padLeft(2, '0');
    return '${_departureTime.month}/${_departureTime.day}/${_departureTime.year} · $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SingleChildScrollView(
        child: Column(
          children: [
            // HEADER
            Container(
              width: double.infinity,
              padding: const EdgeInsets.only(top: 50, left: 24, right: 24, bottom: 24),
              decoration: const BoxDecoration(color: AppColors.headerNavy),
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
                  const Text('Post a Ride', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text('Offer seats to students heading the same way.', style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 13)),
                ],
              ),
            ),

            // FORM
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 10),

                  _buildLabel('PICKUP ADDRESS'),
                  CustomTextField(hint: 'e.g. Bitin Junction', icon: Icons.location_on_outlined, controller: _pickupController),
                  const SizedBox(height: 20),

                  _buildLabel('DESTINATION'),
                  CustomTextField(hint: 'e.g. CMDI Main Campus', icon: Icons.location_on, controller: _destinationController),
                  const SizedBox(height: 20),

                  _buildLabel('DEPARTURE TIME'),
                  GestureDetector(
                    onTap: _pickDepartureTime,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFAFAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.inputBorder, width: 1.5),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.access_time, color: AppColors.primaryPurple, size: 20),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _formattedTime,
                              style: const TextStyle(color: AppColors.textDark, fontSize: 14, fontWeight: FontWeight.w500),
                            ),
                          ),
                          const Icon(Icons.chevron_right, color: AppColors.textGrey, size: 20),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  _buildLabel('VEHICLE TYPE'),
                  DropdownButtonFormField<String>(
                    value: _selectedVehicle,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: const Color(0xFFFAFAFC),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.inputBorder)),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.primaryPurple)),
                    ),
                    icon: const Icon(Icons.keyboard_arrow_down, color: AppColors.textGrey),
                    items: _vehicles.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                    onChanged: (val) => setState(() => _selectedVehicle = val!),
                  ),
                  const SizedBox(height: 20),

                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildLabel('SEATS'),
                            CustomTextField(hint: '4', icon: Icons.event_seat_outlined, keyboardType: TextInputType.number, controller: _seatsController),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildLabel('FARE (₱)'),
                            CustomTextField(hint: '50', icon: Icons.attach_money, keyboardType: TextInputType.number, controller: _fareController),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 30),

                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _postRide,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryPurple,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      child: _isLoading
                          ? const CircularProgressIndicator(color: Colors.white)
                          : const Text('Post Ride', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(height: 30),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Text(text, style: const TextStyle(color: AppColors.textGrey, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.0)),
    );
  }
}