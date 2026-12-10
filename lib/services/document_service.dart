
import 'package:flutter/foundation.dart';
import 'package:file_picker/file_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class DocumentService {
  final SupabaseClient _supabase = Supabase.instance.client;

  static const String _bucketName = 'documents';
  static const String _tableName = 'driver_documents';

  /// Upload or replace a driver's document.
  ///
  /// The document_url column stores the Storage path,
  /// NOT a public URL.
  Future<String> uploadDocument({
    required PlatformFile file,
    required String documentType,
    String? driverId,
  }) async {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      throw Exception('You must be logged in to upload documents.');
    }

    final userId = user.id;

    // Prevent uploading documents under another user's ID.
    if (driverId != null && driverId != userId) {
      throw Exception('You cannot upload documents for another user.');
    }

    if (documentType.trim().isEmpty) {
      throw Exception('Document type is required.');
    }

    final fileBytes = file.bytes;

    if (fileBytes == null || fileBytes.isEmpty) {
      throw Exception(
        'Unable to read the selected file. Please select it again.',
      );
    }

    final extension = (file.extension ?? '').toLowerCase();

    if (extension.isEmpty) {
      throw Exception('The selected file has no valid extension.');
    }

    const allowedExtensions = [
      'pdf',
      'jpg',
      'jpeg',
      'png',
    ];

    if (!allowedExtensions.contains(extension)) {
      throw Exception(
        'Invalid file type. Please upload PDF, JPG, JPEG, or PNG.',
      );
    }

    final safeDocumentType = documentType
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9_-]'), '_');

    final timestamp = DateTime.now().millisecondsSinceEpoch;

    final filePath =
        '$userId/${safeDocumentType}_$timestamp.$extension';

    String? uploadedPath;

    try {
      // Retrieve the previous document record.
      final existingDocument = await _supabase
          .from(_tableName)
          .select('document_url')
          .eq('driver_id', userId)
          .eq('document_type', documentType)
          .maybeSingle();

      final oldDocumentValue =
          existingDocument?['document_url'] as String?;

      // Upload the new document to the private bucket.
      await _supabase.storage.from(_bucketName).uploadBinary(
        filePath,
        fileBytes,
        fileOptions: FileOptions(
          contentType: _getContentType(extension),
          upsert: false,
        ),
      );

      uploadedPath = filePath;

      // Save the Storage path instead of a public URL.
      await _supabase.from(_tableName).upsert(
        {
          'driver_id': userId,
          'document_type': documentType,
          'document_url': filePath,
          'status': 'pending',
        },
        onConflict: 'driver_id,document_type',
      );

      // Delete the previous file only after the new record is saved.
      if (oldDocumentValue != null &&
          oldDocumentValue.isNotEmpty) {
        final oldPath = _extractStoragePath(oldDocumentValue);

        if (oldPath != null && oldPath != filePath) {
          try {
            await _supabase.storage
                .from(_bucketName)
                .remove([oldPath]);
          } catch (e) {
            debugPrint('Old document cleanup failed: $e');
          }
        }
      }

      debugPrint('Document uploaded: $documentType');

      // Return the Storage path.
      return filePath;
    } catch (e) {
      // Remove the newly uploaded file if database saving fails.
      if (uploadedPath != null) {
        try {
          await _supabase.storage
              .from(_bucketName)
              .remove([uploadedPath]);
        } catch (cleanupError) {
          debugPrint('Upload cleanup failed: $cleanupError');
        }
      }

      debugPrint('Document upload failed: $e');
      rethrow;
    }
  }

  /// Retrieve documents belonging to the logged-in driver.
  Future<List<Map<String, dynamic>>> getDriverDocuments() async {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      throw Exception('You must be logged in.');
    }

    final response = await _supabase
        .from(_tableName)
        .select()
        .eq('driver_id', user.id);

    return List<Map<String, dynamic>>.from(response);
  }

  /// Generate a temporary signed URL for viewing a private document.
  ///
  /// Accepts either a Storage path or an older public Storage URL.
  Future<String> getDocumentSignedUrl(
    String documentUrl, {
    Duration expiresIn = const Duration(hours: 1),
  }) async {
    if (_supabase.auth.currentUser == null) {
      throw Exception('You must be logged in to view documents.');
    }

    if (documentUrl.trim().isEmpty) {
      throw Exception('Document path is empty.');
    }

    final storagePath = _extractStoragePath(documentUrl);

    if (storagePath == null || storagePath.isEmpty) {
      throw Exception('Invalid document path.');
    }

    final signedUrl = await _supabase.storage
        .from(_bucketName)
        .createSignedUrl(
          storagePath,
          expiresIn.inSeconds,
        );

    return signedUrl;
  }

  /// Delete a document record and its Storage file.
  Future<void> deleteDocument(String documentId) async {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      throw Exception('You must be logged in.');
    }

    final document = await _supabase
        .from(_tableName)
        .select('id, document_url')
        .eq('id', documentId)
        .eq('driver_id', user.id)
        .maybeSingle();

    if (document == null) {
      throw Exception(
        'Document not found or you do not have permission.',
      );
    }

    final documentUrl = document['document_url'] as String?;

    // Remove the Storage file first.
    if (documentUrl != null && documentUrl.isNotEmpty) {
      final storagePath = _extractStoragePath(documentUrl);

      if (storagePath != null) {
        await _supabase.storage
            .from(_bucketName)
            .remove([storagePath]);
      }
    }

    // Delete the database record.
    await _supabase
        .from(_tableName)
        .delete()
        .eq('id', documentId)
        .eq('driver_id', user.id);

    debugPrint('Document deleted: $documentId');
  }

  /// Determine MIME type using the file extension.
  String _getContentType(String extension) {
    switch (extension.toLowerCase()) {
      case 'pdf':
        return 'application/pdf';

      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';

      case 'png':
        return 'image/png';

      default:
        return 'application/octet-stream';
    }
  }

  /// Extract a Storage path from either a raw path or a URL.
  String? _extractStoragePath(String value) {
    try {
      final trimmedValue = value.trim();

      if (!trimmedValue.startsWith('http://') &&
          !trimmedValue.startsWith('https://')) {
        return trimmedValue;
      }

      final uri = Uri.parse(trimmedValue);
      final segments = uri.pathSegments;

      final bucketIndex = segments.indexOf(_bucketName);

      if (bucketIndex == -1 ||
          bucketIndex + 1 >= segments.length) {
        return null;
      }

      return segments.skip(bucketIndex + 1).join('/');
    } catch (e) {
      debugPrint('Could not extract Storage path: $e');
      return null;
    }
  }
}
