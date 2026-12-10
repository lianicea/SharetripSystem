
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ChatService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // ==========================================
  // SEND MESSAGE
  // ==========================================
  Future<void> sendMessage({
    required String tripId,
    required String message,
  }) async {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      throw Exception('You must be logged in to send a message.');
    }

    final cleanTripId = tripId.trim();
    final cleanMessage = message.trim();

    if (cleanTripId.isEmpty) {
      throw Exception('Invalid trip ID.');
    }

    if (cleanMessage.isEmpty) {
      throw Exception('Message cannot be empty.');
    }

    await _supabase.from('messages').insert({
      'trip_id': cleanTripId,
      'sender_id': user.id,
      'message': cleanMessage,
    });
  }

  // ==========================================
  // GET MESSAGES
  // ==========================================
  Future<List<Map<String, dynamic>>> getMessages(
    String tripId,
  ) async {
    final cleanTripId = tripId.trim();

    if (cleanTripId.isEmpty) return [];

    final response = await _supabase
        .from('messages')
        .select('*, sender:users!sender_id(full_name)')
        .eq('trip_id', cleanTripId)
        .order('created_at', ascending: true);

    return List<Map<String, dynamic>>.from(response);
  }

  // ==========================================
  // MARK MESSAGES AS READ
  // ==========================================
  Future<void> markMessagesAsRead(String tripId) async {
    final user = _supabase.auth.currentUser;

    if (user == null) return;

    final cleanTripId = tripId.trim();

    if (cleanTripId.isEmpty) return;

    await _supabase
        .from('messages')
        .update({'is_read': true})
        .eq('trip_id', cleanTripId)
        .neq('sender_id', user.id)
        .eq('is_read', false);
  }

  // ==========================================
  // REALTIME SUBSCRIPTION
  // ==========================================
  RealtimeChannel subscribeToMessages(
    String tripId,
    void Function(List<Map<String, dynamic>>) onUpdate,
  ) {
    final cleanTripId = tripId.trim();

    if (cleanTripId.isEmpty) {
      throw Exception('Invalid trip ID for chat subscription.');
    }

    bool isRefreshing = false;
    bool refreshAgain = false;

    Future<void> refreshMessages() async {
      if (isRefreshing) {
        refreshAgain = true;
        return;
      }

      isRefreshing = true;

      try {
        do {
          refreshAgain = false;

          try {
            final messages = await getMessages(cleanTripId);
            onUpdate(messages);
          } catch (error, stackTrace) {
            debugPrint('Chat refresh error: $error');
            debugPrintStack(stackTrace: stackTrace);
          }
        } while (refreshAgain);
      } finally {
        isRefreshing = false;
      }
    }

    final channel = _supabase
        .channel('messages_$cleanTripId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'trip_id',
            value: cleanTripId,
          ),
          callback: (payload) {
            debugPrint(
              'New chat message received: ${payload.newRecord}',
            );

            unawaited(refreshMessages());
          },
        )
        .subscribe((status, error) {
          debugPrint('Chat Realtime status: $status');

          if (error != null) {
            debugPrint('Chat Realtime error: $error');
          }
        });

    return channel;
  }
}
