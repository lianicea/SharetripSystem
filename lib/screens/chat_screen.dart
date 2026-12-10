
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants/app_colors.dart';
import '../services/chat_service.dart';

class ChatScreen extends StatefulWidget {
  final String tripId;
  final String otherUserName;

  const ChatScreen({
    super.key,
    required this.tripId,
    required this.otherUserName,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final ChatService _chatService = ChatService();

  final TextEditingController _messageController =
      TextEditingController();

  final ScrollController _scrollController = ScrollController();

  final SupabaseClient _supabase = Supabase.instance.client;

  List<Map<String, dynamic>> _messages = [];

  RealtimeChannel? _subscription;

  bool _isLoading = true;
  bool _isSending = false;

  String? get currentUserId => _supabase.auth.currentUser?.id;

  @override
  void initState() {
    super.initState();

    // Subscribe first to avoid missing messages
    // while the initial messages are loading.
    _subscribeToMessages();

    _loadMessages();
  }

  @override
  void dispose() {
    if (_subscription != null) {
      _supabase.removeChannel(_subscription!);
    }

    _messageController.dispose();
    _scrollController.dispose();

    super.dispose();
  }

  // ==========================================
  // LOAD INITIAL MESSAGES
  // ==========================================
  Future<void> _loadMessages() async {
    try {
      final messages = await _chatService.getMessages(widget.tripId);

      if (!mounted) return;

      setState(() {
        // Merge to avoid losing a message received
        // while the initial query was running.
        _messages = _mergeMessages(_messages, messages);
        _isLoading = false;
      });

      _scrollToBottom();

      try {
        await _chatService.markMessagesAsRead(widget.tripId);
      } catch (error) {
        debugPrint('Mark messages as read error: $error');
      }
    } catch (error) {
      debugPrint('Load messages error: $error');

      if (mounted) {
        setState(() => _isLoading = false);

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to load messages. Please try again.'),
          ),
        );
      }
    }
  }

  // ==========================================
  // REMOVE DUPLICATE MESSAGES
  // ==========================================
  List<Map<String, dynamic>> _mergeMessages(
    List<Map<String, dynamic>> existing,
    List<Map<String, dynamic>> incoming,
  ) {
    final Map<String, Map<String, dynamic>> uniqueMessages = {};

    for (final message in existing) {
      final id = message['id'];

      if (id != null) {
        uniqueMessages[id.toString()] = message;
      }
    }

    for (final message in incoming) {
      final id = message['id'];

      if (id != null) {
        uniqueMessages[id.toString()] = message;
      }
    }

    final result = uniqueMessages.values.toList();

    result.sort((a, b) {
      final dateA = DateTime.tryParse(
            a['created_at']?.toString() ?? '',
          ) ??
          DateTime.fromMillisecondsSinceEpoch(0);

      final dateB = DateTime.tryParse(
            b['created_at']?.toString() ?? '',
          ) ??
          DateTime.fromMillisecondsSinceEpoch(0);

      return dateA.compareTo(dateB);
    });

    return result;
  }

  // ==========================================
  // REALTIME SUBSCRIPTION
  // ==========================================
  void _subscribeToMessages() {
    _subscription = _chatService.subscribeToMessages(
      widget.tripId,
      (messages) {
        if (!mounted) return;

        setState(() {
          _messages = messages;
        });

        _scrollToBottom();

        // Mark incoming messages as read.
        _markIncomingMessagesAsRead();
      },
    );
  }

  Future<void> _markIncomingMessagesAsRead() async {
    try {
      await _chatService.markMessagesAsRead(widget.tripId);
    } catch (error) {
      debugPrint('Realtime mark as read error: $error');
    }
  }

  // ==========================================
  // SCROLL TO LATEST MESSAGE
  // ==========================================
  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;

      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  // ==========================================
  // SEND MESSAGE
  // ==========================================
  Future<void> _sendMessage() async {
    if (_isSending) return;

    final text = _messageController.text.trim();

    if (text.isEmpty) return;

    if (currentUserId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please log in again to send messages.'),
        ),
      );
      return;
    }

    setState(() => _isSending = true);

    try {
      await _chatService.sendMessage(
        tripId: widget.tripId,
        message: text,
      );

      if (!mounted) return;

      // Clear only if the user has not typed a new message.
      if (_messageController.text.trim() == text) {
        _messageController.clear();
      }

      FocusScope.of(context).unfocus();
    } catch (error) {
      debugPrint('Send message error: $error');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to send message: $error'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  // ==========================================
  // BUILD SCREEN
  // ==========================================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),
      body: Column(
        children: [
          // HEADER
          Container(
            width: double.infinity,
            padding: const EdgeInsets.only(
              top: 50,
              left: 24,
              right: 24,
              bottom: 20,
            ),
            decoration: const BoxDecoration(
              color: AppColors.headerNavy,
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(30),
                bottomRight: Radius.circular(30),
              ),
            ),
            child: Row(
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
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.otherUserName,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Trip chat',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.7),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // MESSAGES
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(
                      color: AppColors.primaryPurple,
                    ),
                  )
                : _messages.isEmpty
                    ? const Center(
                        child: Text(
                          'No messages yet.\nSay hi to start the conversation!',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.textGrey,
                            fontSize: 14,
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(24),
                        itemCount: _messages.length,
                        itemBuilder: (context, index) {
                          final msg = _messages[index];

                          final isMe =
                              msg['sender_id'] == currentUserId;

                          return _buildMessageBubble(msg, isMe);
                        },
                      ),
          ),

          // MESSAGE INPUT
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFFFAFAFC),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: AppColors.inputBorder,
                        ),
                      ),
                      child: TextField(
                        controller: _messageController,
                        maxLines: 4,
                        minLines: 1,
                        textCapitalization: TextCapitalization.sentences,
                        onSubmitted: (_) {
                          if (!_isSending) _sendMessage();
                        },
                        decoration: const InputDecoration(
                          hintText: 'Type a message...',
                          hintStyle: TextStyle(
                            color: AppColors.textGrey,
                            fontSize: 14,
                          ),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _isSending ? null : _sendMessage,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: _isSending
                            ? AppColors.primaryPurple.withValues(alpha: 0.5)
                            : AppColors.primaryPurple,
                        shape: BoxShape.circle,
                      ),
                      child: _isSending
                          ? const Padding(
                              padding: EdgeInsets.all(14),
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(
                              Icons.send,
                              color: Colors.white,
                              size: 20,
                            ),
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

  // ==========================================
  // MESSAGE BUBBLE
  // ==========================================
  Widget _buildMessageBubble(
    Map<String, dynamic> msg,
    bool isMe,
  ) {
    final time = msg['created_at'] != null
        ? DateTime.tryParse(msg['created_at'].toString())?.toLocal()
        : null;

    final displayTime = time ?? DateTime.now();

    final timeStr =
        '${displayTime.hour.toString().padLeft(2, '0')}:'
        '${displayTime.minute.toString().padLeft(2, '0')}';

    return Align(
      alignment:
          isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 10,
        ),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        decoration: BoxDecoration(
          color: isMe ? AppColors.primaryPurple : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isMe ? 16 : 4),
            bottomRight: Radius.circular(isMe ? 4 : 16),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              msg['message']?.toString() ?? '',
              style: TextStyle(
                color: isMe ? Colors.white : AppColors.textDark,
                fontSize: 14,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              timeStr,
              style: TextStyle(
                color: isMe
                    ? Colors.white70
                    : AppColors.textGrey,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
