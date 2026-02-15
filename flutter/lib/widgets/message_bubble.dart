import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/message.dart';

class MessageBubble extends StatelessWidget {
  final Message message;
  final bool showTime;

  const MessageBubble({
    super.key,
    required this.message,
    this.showTime = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: message.isUser
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        if (showTime) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Center(
              child: Text(
                _formatTime(message.timestamp),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Colors.grey[500],
                ),
              ),
            ),
          ),
        ],
        
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            mainAxisAlignment: message.isUser
                ? MainAxisAlignment.end
                : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // Avatar for AI messages
              if (!message.isUser) ...[
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: _getAvatarColor(),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _getAvatarIcon(),
                    size: 18,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              
              // Message Bubble
              Flexible(
                child: GestureDetector(
                  onLongPress: () => _copyMessage(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: _getBubbleColor(context),
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(20),
                        topRight: const Radius.circular(20),
                        bottomLeft: Radius.circular(message.isUser ? 20 : 4),
                        bottomRight: Radius.circular(message.isUser ? 4 : 20),
                      ),
                      boxShadow: message.type == MessageType.system
                          ? null
                          : [
                              BoxShadow(
                                offset: const Offset(0, 1),
                                blurRadius: 2,
                                color: Colors.black.withOpacity(0.1),
                              ),
                            ],
                      border: message.type == MessageType.system
                          ? Border.all(color: Colors.green.withOpacity(0.3))
                          : message.type == MessageType.error
                              ? Border.all(color: Colors.red.withOpacity(0.3))
                              : null,
                    ),
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.of(context).size.width * 0.75,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Message Type Label (for system/error messages)
                        if (message.type == MessageType.system) ...[
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.info_outline,
                                size: 14,
                                color: Colors.green[700],
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'System',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green[700],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                        ],
                        
                        if (message.type == MessageType.error) ...[
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.error_outline,
                                size: 14,
                                color: Colors.red[700],
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Error',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.red[700],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                        ],
                        
                        // Message Text
                        Text(
                          message.text,
                          style: TextStyle(
                            color: _getTextColor(context),
                            fontSize: 15,
                          ),
                        ),
                        
                        // Ticket ID (if present)
                        if (message.ticketId != null) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.9),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.confirmation_number,
                                  size: 14,
                                  color: Colors.blue,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  message.ticketId!,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.blue,
                                    fontFamily: 'monospace',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              
              // Spacing for user messages
              if (message.isUser) const SizedBox(width: 40),
            ],
          ),
        ),
      ],
    );
  }

  Color _getBubbleColor(BuildContext context) {
    if (message.isUser) {
      return Theme.of(context).primaryColor;
    }
    
    switch (message.type) {
      case MessageType.system:
        return Colors.green[50]!;
      case MessageType.error:
        return Colors.red[50]!;
      case MessageType.normal:
      default:
        return Colors.grey[200]!;
    }
  }

  Color _getTextColor(BuildContext context) {
    if (message.isUser) {
      return Colors.white;
    }
    
    switch (message.type) {
      case MessageType.system:
        return Colors.green[900]!;
      case MessageType.error:
        return Colors.red[900]!;
      case MessageType.normal:
      default:
        return Colors.black87;
    }
  }

  Color _getAvatarColor() {
    switch (message.type) {
      case MessageType.system:
        return Colors.green;
      case MessageType.error:
        return Colors.red;
      case MessageType.normal:
      default:
        return Colors.blue;
    }
  }

  IconData _getAvatarIcon() {
    switch (message.type) {
      case MessageType.system:
        return Icons.settings;
      case MessageType.error:
        return Icons.warning;
      case MessageType.normal:
      default:
        return Icons.support_agent;
    }
  }

  String _formatTime(DateTime time) {
    final now = DateTime.now();
    final difference = now.difference(time);
    
    if (difference.inDays > 0) {
      return '${time.day}/${time.month} at ${_formatHour(time)}';
    } else {
      return 'Today at ${_formatHour(time)}';
    }
  }

  String _formatHour(DateTime time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  void _copyMessage(BuildContext context) {
    Clipboard.setData(ClipboardData(text: message.text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Message copied to clipboard'),
        duration: Duration(seconds: 2),
      ),
    );
  }
}