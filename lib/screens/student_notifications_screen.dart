
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants/app_colors.dart';
import '../services/notification_service.dart';

class StudentNotificationsScreen extends StatefulWidget {
  final VoidCallback? onUnreadCountChanged;

  const StudentNotificationsScreen({
    super.key,
    this.onUnreadCountChanged,
  });

  @override
  State<StudentNotificationsScreen> createState() =>
      _StudentNotificationsScreenState();
}

class _StudentNotificationsScreenState
    extends State<StudentNotificationsScreen> {
  final NotificationService _notificationService = NotificationService();

  final SupabaseClient _supabase = Supabase.instance.client;

  List<Map<String, dynamic>> _notifications = [];

  bool _isLoading = true;
  bool _isMarkingAllRead = false;

  String? _errorMessage;

  RealtimeChannel? _subscription;
  Timer? _refreshTimer;

  int get _unreadCount =>
      _notifications.where((n) => n['is_read'] == false).length;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
    _listenToNotifications();
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();

    if (_subscription != null) {
      _supabase.removeChannel(_subscription!);
    }

    super.dispose();
  }

  // ==========================================
  // LOAD NOTIFICATIONS
  // ==========================================

  Future<void> _loadNotifications({
    bool showLoading = true,
  }) async {
    if (showLoading && mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final result = await _notificationService.getNotifications();

      if (!mounted) return;

      final sortedNotifications = List<Map<String, dynamic>>.from(result);

      sortedNotifications.sort((a, b) {
        final dateA = _parseDate(a['created_at']);
        final dateB = _parseDate(b['created_at']);

        if (dateA == null) return 1;
        if (dateB == null) return -1;

        return dateB.compareTo(dateA);
      });

      setState(() {
        _notifications = sortedNotifications;
        _isLoading = false;
        _errorMessage = null;
      });

      widget.onUnreadCountChanged?.call();
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _errorMessage = 'Unable to load notifications. Please try again.';
      });

      debugPrint('Load notifications error: $e');
    }
  }

  // ==========================================
  // REALTIME LISTENER
  // ==========================================

  void _listenToNotifications() {
    final user = _supabase.auth.currentUser;

    if (user == null) return;

    _subscription = _supabase
        .channel('student_notifications_${user.id}')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: user.id,
          ),
          callback: (payload) {
            _scheduleRefresh();
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: user.id,
          ),
          callback: (payload) {
            _scheduleRefresh();
          },
        )
        .subscribe();
  }

  void _scheduleRefresh() {
    _refreshTimer?.cancel();

    _refreshTimer = Timer(
      const Duration(milliseconds: 400),
      () {
        if (mounted) {
          _loadNotifications(showLoading: false);
        }
      },
    );
  }

  // ==========================================
  // MARK ALL AS READ
  // ==========================================

  Future<void> _markAllAsRead() async {
    if (_unreadCount == 0 || _isMarkingAllRead) return;

    final previousNotifications =
        List<Map<String, dynamic>>.from(_notifications);

    setState(() {
      _isMarkingAllRead = true;

      for (final notification in _notifications) {
        notification['is_read'] = true;
      }
    });

    widget.onUnreadCountChanged?.call();

    try {
      await _notificationService.markAllAsRead();

      if (!mounted) return;

      setState(() {
        _isMarkingAllRead = false;
      });

      _showMessage('All notifications marked as read.');
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _notifications = previousNotifications;
        _isMarkingAllRead = false;
      });

      widget.onUnreadCountChanged?.call();

      _showMessage(
        'Failed to mark notifications as read.',
        isError: true,
      );

      debugPrint('Mark all as read error: $e');
    }
  }

  // ==========================================
  // MARK SINGLE NOTIFICATION AS READ
  // ==========================================

  Future<void> _markAsRead(
    Map<String, dynamic> notification,
  ) async {
    if (notification['is_read'] != false) return;

    final id = notification['id']?.toString();

    if (id == null || id.isEmpty) return;

    final index = _notifications.indexWhere(
      (n) => n['id']?.toString() == id,
    );

    if (index == -1) return;

    setState(() {
      _notifications[index]['is_read'] = true;
    });

    widget.onUnreadCountChanged?.call();

    try {
      await _notificationService.markAsRead(id);
    } catch (e) {
      if (!mounted) return;

      final currentIndex = _notifications.indexWhere(
        (n) => n['id']?.toString() == id,
      );

      if (currentIndex != -1) {
        setState(() {
          _notifications[currentIndex]['is_read'] = false;
        });

        widget.onUnreadCountChanged?.call();
      }

      _showMessage(
        'Unable to update notification.',
        isError: true,
      );

      debugPrint('Mark as read error: $e');
    }
  }

  // ==========================================
  // DELETE NOTIFICATION
  // ==========================================

  Future<bool> _confirmDelete() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete notification?'),
          content: const Text(
            'This notification will be permanently removed.',
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text(
                'Delete',
                style: TextStyle(color: Colors.red),
              ),
            ),
          ],
        );
      },
    );

    return result ?? false;
  }

  Future<void> _removeNotification(
    Map<String, dynamic> notification,
  ) async {
    final id = notification['id']?.toString();

    if (id == null || id.isEmpty) return;

    final index = _notifications.indexWhere(
      (n) => n['id']?.toString() == id,
    );

    if (index == -1) return;

    final removedNotification = Map<String, dynamic>.from(
      _notifications[index],
    );

    setState(() {
      _notifications.removeAt(index);
    });

    widget.onUnreadCountChanged?.call();

    try {
      await _notificationService.deleteNotification(id);

      if (!mounted) return;

      _showMessage('Notification deleted.');
    } catch (e) {
      if (!mounted) return;

      setState(() {
        final alreadyExists = _notifications.any(
          (n) => n['id']?.toString() == id,
        );

        if (!alreadyExists) {
          final restoreIndex = index.clamp(
            0,
            _notifications.length,
          );

          _notifications.insert(
            restoreIndex,
            removedNotification,
          );
        }
      });

      widget.onUnreadCountChanged?.call();

      _showMessage(
        'Failed to delete notification.',
        isError: true,
      );

      debugPrint('Delete notification error: $e');
    }
  }

  // ==========================================
  // HELPERS
  // ==========================================

  void _showMessage(
    String message, {
    bool isError = false,
  }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: isError
              ? Colors.red.shade700
              : const Color(0xFF25243A),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
  }

  DateTime? _parseDate(dynamic value) {
    if (value == null) return null;

    try {
      return DateTime.parse(value.toString()).toLocal();
    } catch (_) {
      return null;
    }
  }

  String _formatDate(dynamic value) {
    final date = _parseDate(value);

    if (date == null) return '';

    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.isNegative) {
      return 'Just now';
    }

    if (difference.inMinutes < 1) return 'Just now';

    if (difference.inMinutes < 60) {
      return '${difference.inMinutes} min ago';
    }

    if (difference.inHours < 24 && _isSameDay(date, now)) {
      return '${difference.inHours} hr ago';
    }

    if (_isSameDay(date, now.subtract(const Duration(days: 1)))) {
      return 'Yesterday, ${_formatTime(date)}';
    }

    if (difference.inDays < 7) {
      return '${difference.inDays} days ago';
    }

    return '${date.day}/${date.month}/${date.year}';
  }

  String _formatTime(DateTime date) {
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour >= 12 ? 'PM' : 'AM';

    return '$hour:$minute $period';
  }

  bool _isSameDay(DateTime first, DateTime second) {
    return first.year == second.year &&
        first.month == second.month &&
        first.day == second.day;
  }

  String _dateGroup(dynamic value) {
    final date = _parseDate(value);

    if (date == null) return 'Earlier';

    final now = DateTime.now();

    if (_isSameDay(date, now)) return 'Today';

    if (_isSameDay(
      date,
      now.subtract(const Duration(days: 1)),
    )) {
      return 'Yesterday';
    }

    return 'Earlier';
  }

  IconData _notificationIcon(Map<String, dynamic> notification) {
    final type = (
      '${notification['type'] ?? ''} '
      '${notification['title'] ?? ''} '
      '${notification['message'] ?? ''}'
    ).toLowerCase();

    if (type.contains('accept')) {
      return Icons.check_circle_outline;
    }

    if (type.contains('reject') || type.contains('decline')) {
      return Icons.cancel_outlined;
    }

    if (type.contains('cancel')) {
      return Icons.event_busy_outlined;
    }

    if (type.contains('complete')) {
      return Icons.task_alt_outlined;
    }

    if (type.contains('message') || type.contains('chat')) {
      return Icons.chat_bubble_outline;
    }

    if (type.contains('ride') || type.contains('trip') ||
        type.contains('booking')) {
      return Icons.directions_car_outlined;
    }

    if (type.contains('rating') || type.contains('review')) {
      return Icons.star_outline;
    }

    if (type.contains('payment') || type.contains('fare')) {
      return Icons.payments_outlined;
    }

    return Icons.notifications_none;
  }

  // ==========================================
  // BUILD
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _buildHeader(),

        Expanded(
          child: _buildContent(),
        ),
      ],
    );
  }

  // ==========================================
  // HEADER
  // ==========================================

  Widget _buildHeader() {
    return Container(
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
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Notifications',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (_unreadCount > 0)
                TextButton(
                  onPressed: _isMarkingAllRead
                      ? null
                      : _markAllAsRead,
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                  ),
                  child: _isMarkingAllRead
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'Mark all read',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(
                Icons.notifications_active_outlined,
                color: Colors.white70,
                size: 16,
              ),
              const SizedBox(width: 7),
              Text(
                '$_unreadCount unread notification'
                '${_unreadCount == 1 ? '' : 's'}',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.75),
                  fontSize: 13,
                ),
              ),
              const Spacer(),
              if (_unreadCount > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primaryPurple,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '$_unreadCount NEW',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================
  // CONTENT
  // ==========================================

  Widget _buildContent() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          color: AppColors.primaryPurple,
        ),
      );
    }

    if (_errorMessage != null && _notifications.isEmpty) {
      return _buildErrorState();
    }

    if (_notifications.isEmpty) {
      return _buildEmptyState();
    }

    final groups = <String, List<Map<String, dynamic>>>{
      'Today': [],
      'Yesterday': [],
      'Earlier': [],
    };

    for (final notification in _notifications) {
      final group = _dateGroup(notification['created_at']);
      groups[group]!.add(notification);
    }

    return RefreshIndicator(
      onRefresh: () => _loadNotifications(showLoading: false),
      color: AppColors.primaryPurple,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        children: [
          for (final group in groups.entries)
            if (group.value.isNotEmpty) ...[
              _buildSectionTitle(
                group.key,
                group.value.length,
              ),
              const SizedBox(height: 12),
              for (final notification in group.value)
                _buildNotificationCard(notification),
              const SizedBox(height: 12),
            ],
          const SizedBox(height: 10),
          Center(
            child: Text(
              'You\'re all caught up!',
              style: TextStyle(
                color: AppColors.textGrey.withValues(alpha: 0.7),
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // SECTION TITLE
  // ==========================================

  Widget _buildSectionTitle(String title, int count) {
    return Padding(
      padding: const EdgeInsets.only(left: 3),
      child: Row(
        children: [
          Text(
            title,
            style: const TextStyle(
              color: AppColors.textDark,
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 3,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFFF0F1FF),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '$count',
              style: const TextStyle(
                color: AppColors.primaryPurple,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // NOTIFICATION CARD
  // ==========================================

  Widget _buildNotificationCard(
    Map<String, dynamic> notification,
  ) {
    final isUnread = notification['is_read'] == false;
    final id = notification['id']?.toString() ?? '';

    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Dismissible(
        key: ValueKey('notification_$id'),
        direction: DismissDirection.endToStart,
        confirmDismiss: (_) => _confirmDelete(),
        onDismissed: (_) => _removeNotification(notification),
        background: Container(
          margin: const EdgeInsets.only(bottom: 0),
          padding: const EdgeInsets.only(right: 22),
          alignment: Alignment.centerRight,
          decoration: BoxDecoration(
            color: Colors.red.shade600,
            borderRadius: BorderRadius.circular(18),
          ),
          child: const Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.delete_outline,
                color: Colors.white,
                size: 25,
              ),
              SizedBox(height: 4),
              Text(
                'Delete',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: isUnread
                ? () => _markAsRead(notification)
                : null,
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: isUnread
                    ? const Color(0xFFFAF9FF)
                    : Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isUnread
                      ? AppColors.primaryPurple.withValues(alpha: 0.25)
                      : const Color(0xFFEEEEF2),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.025),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: isUnread
                          ? const Color(0xFFEDEAFF)
                          : const Color(0xFFF3F3F6),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      _notificationIcon(notification),
                      color: isUnread
                          ? AppColors.primaryPurple
                          : AppColors.textGrey,
                      size: 23,
                    ),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                notification['title']?.toString() ??
                                    'Notification',
                                style: TextStyle(
                                  color: AppColors.textDark,
                                  fontSize: 14,
                                  fontWeight: isUnread
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  height: 1.3,
                                ),
                              ),
                            ),
                            if (isUnread) ...[
                              const SizedBox(width: 8),
                              Container(
                                width: 8,
                                height: 8,
                                margin: const EdgeInsets.only(top: 5),
                                decoration: const BoxDecoration(
                                  color: AppColors.primaryPurple,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          notification['message']?.toString() ?? '',
                          style: const TextStyle(
                            color: AppColors.textGrey,
                            fontSize: 12,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            const Icon(
                              Icons.access_time,
                              size: 12,
                              color: AppColors.textGrey,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              _formatDate(notification['created_at']),
                              style: const TextStyle(
                                color: AppColors.textGrey,
                                fontSize: 10,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const Spacer(),
                            if (isUnread)
                              const Text(
                                'UNREAD',
                                style: TextStyle(
                                  color: AppColors.primaryPurple,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // ERROR STATE
  // ==========================================

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              color: AppColors.textGrey,
              size: 55,
            ),
            const SizedBox(height: 16),
            const Text(
              'Something went wrong',
              style: TextStyle(
                color: AppColors.textDark,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage ?? 'Please try again.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textGrey,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: _loadNotifications,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryPurple,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // EMPTY STATE
  // ==========================================

  Widget _buildEmptyState() {
    return RefreshIndicator(
      onRefresh: () => _loadNotifications(showLoading: false),
      color: AppColors.primaryPurple,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(
            height: MediaQuery.of(context).size.height * 0.48,
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0F1FF),
                      borderRadius: BorderRadius.circular(27),
                    ),
                    child: const Icon(
                      Icons.notifications_off_outlined,
                      color: AppColors.primaryPurple,
                      size: 42,
                    ),
                  ),
                  const SizedBox(height: 19),
                  const Text(
                    'No notifications yet',
                    style: TextStyle(
                      color: AppColors.textDark,
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'We\'ll let you know when something happens.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textGrey,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
