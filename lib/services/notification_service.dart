
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'notification_helper.dart';

class NotificationService {
  final SupabaseClient _supabase = Supabase.instance.client;

  String? get _currentUserId => _supabase.auth.currentUser?.id;

  // ==========================================
  // GET NOTIFICATIONS
  // ==========================================

  Future<List<Map<String, dynamic>>> getNotifications() async {
    final userId = _currentUserId;

    if (userId == null) {
      return [];
    }

    try {
      final response = await _supabase
          .from('notifications')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      debugPrint('Get notifications error: $e');
      rethrow;
    }
  }

  // ==========================================
  // GET UNREAD COUNT
  // ==========================================

  Future<int> getUnreadCount() async {
    final userId = _currentUserId;

    if (userId == null) {
      return 0;
    }

    try {
      final response = await _supabase
          .from('notifications')
          .select('id')
          .eq('user_id', userId)
          .eq('is_read', false);

      return response.length;
    } catch (e) {
      debugPrint('Get unread count error: $e');
      rethrow;
    }
  }

  // ==========================================
  // MARK AS READ
  // ==========================================

  Future<void> markAsRead(String notificationId) async {
    final userId = _currentUserId;
    final id = notificationId.trim();

    if (userId == null) {
      throw Exception('You must be logged in.');
    }

    if (id.isEmpty) {
      throw Exception('Invalid notification ID.');
    }

    try {
      await _supabase
          .from('notifications')
          .update({'is_read': true})
          .eq('id', id)
          .eq('user_id', userId);
    } catch (e) {
      debugPrint('Mark as read error: $e');
      rethrow;
    }
  }

  // ==========================================
  // MARK ALL AS READ
  // ==========================================

  Future<void> markAllAsRead() async {
    final userId = _currentUserId;

    if (userId == null) {
      throw Exception('You must be logged in.');
    }

    try {
      await _supabase
          .from('notifications')
          .update({'is_read': true})
          .eq('user_id', userId)
          .eq('is_read', false);
    } catch (e) {
      debugPrint('Mark all as read error: $e');
      rethrow;
    }
  }

  // ==========================================
  // DELETE NOTIFICATION
  // ==========================================

  Future<void> deleteNotification(String notificationId) async {
    final userId = _currentUserId;
    final id = notificationId.trim();

    if (userId == null) {
      throw Exception('You must be logged in.');
    }

    if (id.isEmpty) {
      throw Exception('Invalid notification ID.');
    }

    try {
      await _supabase
          .from('notifications')
          .delete()
          .eq('id', id)
          .eq('user_id', userId);
    } catch (e) {
      debugPrint('Delete notification error: $e');
      rethrow;
    }
  }

  // ==========================================
  // CREATE NOTIFICATION
  // ==========================================

  Future<void> createNotification({
    required String userId,
    required String title,
    required String message,
  }) async {
    final cleanUserId = userId.trim();
    final cleanTitle = title.trim();
    final cleanMessage = message.trim();

    if (cleanUserId.isEmpty) {
      throw Exception('Recipient user ID is required.');
    }

    if (cleanTitle.isEmpty) {
      throw Exception('Notification title is required.');
    }

    if (cleanMessage.isEmpty) {
      throw Exception('Notification message is required.');
    }

    try {
      // Save notification to Supabase first.
      await _supabase.from('notifications').insert({
        'user_id': cleanUserId,
        'title': cleanTitle,
        'message': cleanMessage,
        'is_read': false,
      });
    } catch (e) {
      debugPrint('Create notification error: $e');
      rethrow;
    }

    // Local popup is separate from the database operation.
    // A popup failure should not undo the saved notification.
    if (_currentUserId == cleanUserId) {
      try {
        await NotificationHelper.showNotification(
          id: DateTime.now().millisecondsSinceEpoch % 100000,
          title: cleanTitle,
          body: cleanMessage,
        );
      } catch (e) {
        debugPrint('Local notification popup error: $e');
      }
    }
  }

  // ==========================================
  // TRIP EVENT NOTIFICATIONS
  // ==========================================

  Future<void> notifyDriverNewRequest(
    String driverId,
    String studentName,
  ) async {
    await createNotification(
      userId: driverId,
      title: 'New Ride Request',
      message: '$studentName requested a ride. Check the Requests tab.',
    );
  }

  Future<void> notifyStudentRideAccepted(
    String studentId,
    String driverName,
  ) async {
    await createNotification(
      userId: studentId,
      title: 'Ride Accepted',
      message: '$driverName accepted your ride. Your driver is on the way!',
    );
  }

  Future<void> notifyStudentRideStarted(String studentId) async {
    await createNotification(
      userId: studentId,
      title: 'Ride Started',
      message: 'Your driver has started the trip. Enjoy your ride!',
    );
  }

  Future<void> notifyStudentRideCompleted(String studentId) async {
    await createNotification(
      userId: studentId,
      title: 'Ride Completed',
      message: 'Your ride has been completed. Please rate your driver.',
    );
  }

  Future<void> notifyDriverRideCancelled(String driverId) async {
    await createNotification(
      userId: driverId,
      title: 'Ride Cancelled',
      message: 'The student cancelled the ride.',
    );
  }

  // ==========================================
  // POSTED RIDE NOTIFICATIONS
  // ==========================================

  Future<void> notifyDriverNewBooking(
    String driverId,
    String studentName,
    String route,
  ) async {
    await createNotification(
      userId: driverId,
      title: 'New Booking',
      message: '$studentName booked your posted ride: $route',
    );
  }

  Future<void> notifyStudentPostedRideCancelled(
    String studentId,
  ) async {
    await createNotification(
      userId: studentId,
      title: 'Posted Ride Cancelled',
      message: 'The driver cancelled the posted ride you booked.',
    );
  }

  // ==========================================
  // PAYMENT NOTIFICATIONS
  // ==========================================

  Future<void> notifyDriverPaymentReceived(
    String driverId,
    double amount,
  ) async {
    await createNotification(
      userId: driverId,
      title: 'Payment Received',
      message:
          'You received ₱${amount.toStringAsFixed(2)} from a completed trip.',
    );
  }

  Future<void> notifyDriverPayoutApproved(
    String driverId,
    double amount,
  ) async {
    await createNotification(
      userId: driverId,
      title: 'Payout Approved',
      message:
          'Your payout of ₱${amount.toStringAsFixed(2)} has been approved.',
    );
  }

  Future<void> notifyDriverPayoutRejected(
    String driverId,
    double amount,
    String reason,
  ) async {
    await createNotification(
      userId: driverId,
      title: 'Payout Rejected',
      message:
          'Your payout of ₱${amount.toStringAsFixed(2)} was rejected. Reason: $reason',
    );
  }

  // ==========================================
  // DOCUMENT NOTIFICATIONS
  // ==========================================

  Future<void> notifyDriverDocumentVerified(
    String driverId,
    String docType,
  ) async {
    await createNotification(
      userId: driverId,
      title: 'Document Verified',
      message: 'Your $docType has been verified.',
    );
  }

  Future<void> notifyDriverDocumentRejected(
    String driverId,
    String docType,
    String reason,
  ) async {
    await createNotification(
      userId: driverId,
      title: 'Document Rejected',
      message:
          'Your $docType was rejected. Reason: $reason. Please re-upload.',
    );
  }

  Future<void> notifyDriverAccountVerified(String driverId) async {
    await createNotification(
      userId: driverId,
      title: 'Account Verified!',
      message:
          'Congratulations! Your account is now fully verified. You can start accepting rides.',
    );
  }
}
