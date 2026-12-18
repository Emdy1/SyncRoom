import 'dart:async';

class ChatRoom {
  ChatRoom({required this.id, required this.name, required this.hostUsername});

  final String id;
  final String name;
  String hostUsername;
  final List<ChatMessage> messages = [];
  final Set<String> members = {};
}

class ChatMessage {
  ChatMessage({
    required this.id,
    required this.username,
    required this.text,
    required this.sentAt,
    this.replyTo,
    this.isSystem = false,
  });

  final String id;
  final String username;
  final String text;
  final DateTime sentAt;
  final ChatReplyReference? replyTo;
  final bool isSystem;
  final Map<String, Set<String>> reactions = {};

  Map<String, Object?> toJson(String? currentUsername) => {
    'id': id,
    'username': username,
    'text': text,
    'sentAt': sentAt.toIso8601String(),
    'replyTo': replyTo?.toJson(),
    'isSystem': isSystem,
    'reactions': reactionSummary(currentUsername),
  };

  List<Map<String, Object?>> reactionSummary(String? currentUsername) => [
    for (final entry in reactions.entries)
      if (entry.value.isNotEmpty)
        {
          'emoji': entry.key,
          'count': entry.value.length,
          'reactedByMe':
              currentUsername != null && entry.value.contains(currentUsername),
        },
  ];
}

class ChatReplyReference {
  const ChatReplyReference({
    required this.messageId,
    required this.username,
    required this.text,
  });

  final String messageId;
  final String username;
  final String text;

  Map<String, Object?> toJson() => {
    'messageId': messageId,
    'username': username,
    'text': text,
  };
}

class UserSession {
  UserSession({required this.id, required this.send});

  final String id;
  final void Function(Map<String, Object?>) send;
  String? username;
  String? roomId;
  bool isTyping = false;
  Timer? typingTimer;

  bool get isAuthenticated => username != null;
}
