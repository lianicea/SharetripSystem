
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

import '../core/constants/app_colors.dart';
import '../services/document_service.dart';

class DriverDocumentsScreen extends StatefulWidget {
  const DriverDocumentsScreen({super.key});

  @override
  State<DriverDocumentsScreen> createState() =>
      _DriverDocumentsScreenState();
}

class _DriverDocumentsScreenState
    extends State<DriverDocumentsScreen> {
  final DocumentService _documentService = DocumentService();

  List<Map<String, dynamic>> _documents = [];

  bool _isLoading = true;
  bool _hasError = false;

  String? _uploadingType;

  final List<Map<String, String>> _documentTypes = [
    {'type': 'license', 'title': "Driver's License"},
    {'type': 'or_cr', 'title': 'Vehicle Registration (OR/CR)'},
    {'type': 'school_id', 'title': 'School ID'},
    {'type': 'nbi', 'title': 'NBI Clearance'},
  ];

  @override
  void initState() {
    super.initState();
    _loadDocuments();
  }

  Future<void> _loadDocuments() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    try {
      final docs = await _documentService.getDriverDocuments();

      if (!mounted) return;

      setState(() {
        _documents = docs;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Load documents error: $e');

      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _hasError = true;
      });
    }
  }

  Future<void> _pickAndUpload(String docType) async {
    if (_uploadingType != null) return;

    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
        allowMultiple: false,
        withData: true,
      );

      if (result == null || result.files.isEmpty) return;

      final pickedFile = result.files.single;

      if (pickedFile.size <= 0) {
        _showMessage('Selected file is empty.', isError: true);
        return;
      }

      final extension = pickedFile.extension?.toLowerCase();

      if (extension == null ||
          !['jpg', 'jpeg', 'png', 'pdf'].contains(extension)) {
        _showMessage(
          'Only JPG, JPEG, PNG and PDF files are allowed.',
          isError: true,
        );
        return;
      }

      if (pickedFile.bytes == null && pickedFile.path == null) {
        _showMessage(
          'Unable to read the selected file.',
          isError: true,
        );
        return;
      }

      setState(() => _uploadingType = docType);

      await _documentService.uploadDocument(
        file: pickedFile,
        documentType: docType,
      );

      await _loadDocuments();

      if (!mounted) return;

      _showMessage(
        'Document uploaded successfully! Waiting for verification.',
      );
    } catch (e) {
      debugPrint('Document upload error: $e');

      _showMessage(
        'Upload failed: ${e.toString()}',
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _uploadingType = null);
      }
    }
  }

  void _showMessage(
    String message, {
    bool isError = false,
  }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : null,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Map<String, dynamic>? _findDocument(String type) {
    for (final document in _documents) {
      if (document['document_type'] == type) {
        return document;
      }
    }

    return null;
  }

  String _getStatusLabel(String? status) {
    switch (status?.toLowerCase()) {
      case 'verified':
        return 'Verified';
      case 'pending':
        return 'Pending Review';
      case 'rejected':
        return 'Rejected';
      default:
        return 'Not Uploaded';
    }
  }

  Color _getStatusColor(String? status) {
    switch (status?.toLowerCase()) {
      case 'verified':
        return const Color(0xFF1B8A5A);
      case 'pending':
        return Colors.orange;
      case 'rejected':
        return Colors.red;
      default:
        return AppColors.textGrey;
    }
  }

  Color _getStatusBackground(String? status) {
    switch (status?.toLowerCase()) {
      case 'verified':
        return const Color(0xFFE8F8F0);
      case 'pending':
        return const Color(0xFFFFF3E0);
      case 'rejected':
        return const Color(0xFFFFEBEE);
      default:
        return const Color(0xFFF0F1F5);
    }
  }

  String _formatDate(dynamic value) {
    if (value == null) return '';

    try {
      final date = DateTime.parse(value.toString()).toLocal();

      return '${date.month}/${date.day}/${date.year}';
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),
      body: RefreshIndicator(
        onRefresh: _loadDocuments,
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
                    const SizedBox(height: 20),
                    const Text(
                      'Verification Documents',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Manage your submitted documents',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.7),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // INFORMATION BANNER
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0F1FF),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: AppColors.primaryPurple,
                        size: 20,
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'All required documents must be verified before you can accept rides.',
                          style: TextStyle(
                            color: AppColors.textDark,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // DOCUMENT LIST
              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: CircularProgressIndicator(
                    color: AppColors.primaryPurple,
                  ),
                )
              else if (_hasError)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.error_outline,
                        size: 45,
                        color: Colors.red,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Unable to load documents.',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: _loadDocuments,
                        child: const Text('Try Again'),
                      ),
                    ],
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    children: _documentTypes.map((docType) {
                      final existingDoc =
                          _findDocument(docType['type']!);

                      final isUploading =
                          _uploadingType == docType['type'];

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _buildDocumentCard(
                          title: docType['title']!,
                          docType: docType['type']!,
                          existingDoc: existingDoc,
                          isUploading: isUploading,
                        ),
                      );
                    }).toList(),
                  ),
                ),

              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDocumentCard({
    required String title,
    required String docType,
    Map<String, dynamic>? existingDoc,
    required bool isUploading,
  }) {
    final status =
        existingDoc?['status']?.toString().toLowerCase();

    final statusLabel = _getStatusLabel(status);
    final statusColor = _getStatusColor(status);
    final statusBg = _getStatusBackground(status);

    final isVerified = status == 'verified';

    final uploadDate = _formatDate(
      existingDoc?['created_at'] ??
          existingDoc?['uploaded_at'],
    );

    final canUpload = !isVerified && _uploadingType == null;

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
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFFF0F1FF),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.description_outlined,
                  color: AppColors.primaryPurple,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.textDark,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 6),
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
                  statusLabel,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),

          if (uploadDate.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Last uploaded: $uploadDate',
              style: const TextStyle(
                color: AppColors.textGrey,
                fontSize: 11,
              ),
            ),
          ],

          if (status == 'rejected') ...[
            const SizedBox(height: 10),
            const Row(
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  color: Colors.red,
                  size: 16,
                ),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Your document was rejected. Please upload a new copy.',
                    style: TextStyle(
                      color: Colors.red,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ],

          const SizedBox(height: 12),

          SizedBox(
            width: double.infinity,
            height: 40,
            child: OutlinedButton(
              onPressed: canUpload
                  ? () => _pickAndUpload(docType)
                  : null,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primaryPurple,
                side: BorderSide(
                  color: AppColors.primaryPurple.withValues(alpha: 0.5),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: isUploading
                  ? const SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    )
                  : Text(
                      isVerified
                          ? 'Verified'
                          : existingDoc != null
                              ? 'Re-upload Document'
                              : 'Upload Document',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
