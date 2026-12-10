import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../core/constants/app_colors.dart';
import '../widgets/custom_textfield.dart';
import 'driver_password_screen.dart';

class DriverVehicleScreen extends StatefulWidget {
  final String fullName;
  final String email;
  final String contactNumber;
  final String course;
  final String licenseNumber;

  const DriverVehicleScreen({
    super.key,
    required this.fullName,
    required this.email,
    required this.contactNumber,
    required this.course,
    required this.licenseNumber,
  });

  @override
  State<DriverVehicleScreen> createState() => _DriverVehicleScreenState();
}

class _DriverVehicleScreenState extends State<DriverVehicleScreen> {
  String? _selectedVehicleType;
  final List<String> _vehicleTypes = ['Motorcycle', 'Tricycle'];

  final TextEditingController _plateController = TextEditingController();
  final TextEditingController _makeModelController = TextEditingController();
  final TextEditingController _seatsController = TextEditingController();
  final TextEditingController _colorController = TextEditingController();

  // Use PlatformFile instead of File
  Map<String, PlatformFile?> _documents = {
    'license': null,
    'or_cr': null,
    'school_id': null,
  };

  bool _isLoading = false;

  @override
  void dispose() {
    _plateController.dispose();
    _makeModelController.dispose();
    _seatsController.dispose();
    _colorController.dispose();
    super.dispose();
  }

  Future<void> _pickDocument(String docType) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
        withData: kIsWeb, // Para makuha yung bytes sa web
      );

      if (result == null || result.files.single == null) return;

      final pickedFile = result.files.single;

      // Validate na may laman
      if (kIsWeb && pickedFile.bytes == null) return;
      if (!kIsWeb && pickedFile.path == null) return;

      setState(() {
        _documents[docType] = pickedFile;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to pick file: ${e.toString()}')),
        );
      }
    }
  }

  Future<void> _continueToPassword() async {
    if (_selectedVehicleType == null ||
        _plateController.text.isEmpty ||
        _makeModelController.text.isEmpty ||
        _seatsController.text.isEmpty ||
        _colorController.text.isEmpty) {
      _showError('Please fill in all vehicle details.');
      return;
    }

    if (_documents['license'] == null || _documents['or_cr'] == null || _documents['school_id'] == null) {
      _showError('Please upload all required documents.');
      return;
    }

    setState(() => _isLoading = true);

    try {
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => DriverPasswordScreen(
              fullName: widget.fullName,
              email: widget.email,
              contactNumber: widget.contactNumber,
              course: widget.course,
              licenseNumber: widget.licenseNumber,
              vehicleType: _selectedVehicleType,
              plateNumber: _plateController.text.trim(),
              makeModel: _makeModelController.text.trim(),
              seatsAvailable: int.tryParse(_seatsController.text) ?? 4,
              vehicleColor: _colorController.text.trim(),
              licenseDoc: _documents['license'],
              orCrDoc: _documents['or_cr'],
              schoolIdDoc: _documents['school_id'],
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) _showError('Error: ${e.toString()}');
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SingleChildScrollView(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.only(top: 50, left: 24, right: 24, bottom: 30),
              decoration: const BoxDecoration(color: AppColors.headerNavy),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.arrow_back, color: Colors.white, size: 14),
                          SizedBox(width: 4),
                          Text('Back', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 70, height: 70,
                        decoration: BoxDecoration(color: AppColors.primaryPurple, borderRadius: BorderRadius.circular(20)),
                        child: const Icon(Icons.directions_car_filled_rounded, color: Colors.white, size: 36),
                      ),
                      const SizedBox(width: 16),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('STUDENT DRIVER PORTAL', style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
                            SizedBox(height: 4),
                            Text('ShareTrip Drive', style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800, height: 1.1)),
                            SizedBox(height: 4),
                            Text('Share the Ride. Connect with Students.', style: TextStyle(color: Colors.white70, fontSize: 12)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 10),
                  const Text('Vehicle details', style: TextStyle(color: AppColors.textDark, fontSize: 28, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  const Text('Add your vehicle and verification documents.', style: TextStyle(color: AppColors.textGrey, fontSize: 14, height: 1.5)),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: const [
                      Text('Step 2 of 3', style: TextStyle(color: AppColors.textDark, fontSize: 12, fontWeight: FontWeight.bold)),
                      Text('67%', style: TextStyle(color: AppColors.primaryPurple, fontSize: 12, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(
                      value: 0.67,
                      minHeight: 8,
                      backgroundColor: Colors.grey.shade200,
                      valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primaryPurple),
                    ),
                  ),
                  const SizedBox(height: 32),
                  _buildLabel('VEHICLE TYPE'),
                  DropdownButtonFormField<String>(
                    value: _selectedVehicleType,
                    decoration: _inputDecoration(),
                    icon: const Icon(Icons.keyboard_arrow_down, color: AppColors.textGrey),
                    items: _vehicleTypes.map((type) => DropdownMenuItem(value: type, child: Text(type))).toList(),
                    onChanged: (val) => setState(() => _selectedVehicleType = val),
                  ),
                  const SizedBox(height: 20),
                  _buildLabel('PLATE NUMBER'),
                  CustomTextField(hint: 'ABC 1234', icon: Icons.confirmation_number_outlined, controller: _plateController),
                  const SizedBox(height: 20),
                  _buildLabel('MAKE / MODEL'),
                  CustomTextField(hint: 'Honda Click 160', icon: Icons.directions_car_outlined, controller: _makeModelController),
                  const SizedBox(height: 20),
                  _buildLabel('SEATS AVAILABLE'),
                  CustomTextField(hint: '4', icon: Icons.event_seat_outlined, keyboardType: TextInputType.number, controller: _seatsController),
                  const SizedBox(height: 20),
                  _buildLabel('COLOR'),
                  CustomTextField(hint: 'Pearl White', icon: Icons.color_lens_outlined, controller: _colorController),
                  const SizedBox(height: 24),
                  const Text('VERIFICATION DOCUMENTS', style: TextStyle(color: AppColors.textDark, fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 0.5)),
                  const SizedBox(height: 12),
                  _buildDocumentUpload('license', "Driver's License", Icons.badge_outlined),
                  const SizedBox(height: 12),
                  _buildDocumentUpload('or_cr', 'Vehicle Registration (OR/CR)', Icons.description_outlined),
                  const SizedBox(height: 12),
                  _buildDocumentUpload('school_id', 'School ID', Icons.school_outlined),
                  const SizedBox(height: 30),
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _continueToPassword,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryPurple,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      child: _isLoading
                          ? const CircularProgressIndicator(color: Colors.white)
                          : const Text('Continue', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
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

  Widget _buildDocumentUpload(String docType, String title, IconData icon) {
    final file = _documents[docType];
    final isUploaded = file != null;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isUploaded ? const Color(0xFFE8F8F0) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isUploaded ? const Color(0xFF1B8A5A) : AppColors.inputBorder, width: 1.5),
      ),
      child: Row(
        children: [
          Icon(isUploaded ? Icons.check_circle : icon, color: isUploaded ? const Color(0xFF1B8A5A) : AppColors.primaryPurple, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: AppColors.textDark, fontSize: 13, fontWeight: FontWeight.bold)),
                if (isUploaded) 
                  Text(
                    file.name, // Gamitin ang .name imbes na .path
                    style: const TextStyle(color: AppColors.textGrey, fontSize: 11),
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => _pickDocument(docType),
            child: Text(isUploaded ? 'Change' : 'Upload', style: const TextStyle(color: AppColors.primaryPurple, fontSize: 12, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration() {
    return InputDecoration(
      filled: true,
      fillColor: const Color(0xFFFAFAFC),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.inputBorder)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.primaryPurple)),
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Text(text, style: const TextStyle(color: AppColors.textGrey, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.0)),
    );
  }
}