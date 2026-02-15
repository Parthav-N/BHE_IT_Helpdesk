class Message {
  final String id;
  final String text;
  final bool isUser;
  final DateTime timestamp;
  final String? ticketId;
  final MessageType type;

  Message({
    String? id,
    required this.text,
    required this.isUser,
    DateTime? timestamp,
    this.ticketId,
    this.type = MessageType.normal,
  }) : id = id ?? DateTime.now().millisecondsSinceEpoch.toString(),
       timestamp = timestamp ?? DateTime.now();

  // Factory constructor for different message types
  factory Message.user(String text) {
    return Message(
      text: text,
      isUser: true,
      type: MessageType.normal,
    );
  }

  factory Message.ai(String text) {
    return Message(
      text: text,
      isUser: false,
      type: MessageType.normal,
    );
  }

  factory Message.system(String text, {String? ticketId}) {
    return Message(
      text: text,
      isUser: false,
      type: MessageType.system,
      ticketId: ticketId,
    );
  }

  factory Message.error(String text) {
    return Message(
      text: text,
      isUser: false,
      type: MessageType.error,
    );
  }

  // Convert from/to JSON for persistence
  factory Message.fromJson(Map<String, dynamic> json) {
    return Message(
      id: json['id'],
      text: json['text'] ?? '',
      isUser: json['isUser'] ?? false,
      timestamp: json['timestamp'] != null 
          ? DateTime.parse(json['timestamp']) 
          : DateTime.now(),
      ticketId: json['ticketId'],
      type: MessageType.values[json['type'] ?? 0],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'text': text,
      'isUser': isUser,
      'timestamp': timestamp.toIso8601String(),
      'ticketId': ticketId,
      'type': type.index,
    };
  }
}

enum MessageType {
  normal,
  system,
  error,
}