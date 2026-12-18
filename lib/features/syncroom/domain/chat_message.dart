class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.username,
    required this.text,
    required this.sentAt,
    this.reactions = const [],
    this.replyTo,
    this.isSystem = false,
  });

  final String id;
  final String username;
  final String text;
  final DateTime sentAt;
  final List<MessageReaction> reactions;
  final ReplyReference? replyTo;
  final bool isSystem;

  ChatMessage copyWith({List<MessageReaction>? reactions}) => ChatMessage(
    id: id,
    username: username,
    text: text,
    sentAt: sentAt,
    reactions: reactions ?? this.reactions,
    replyTo: replyTo,
    isSystem: isSystem,
  );

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
    id: json['id'] as String,
    username: json['username'] as String,
    text: json['text'] as String,
    sentAt: DateTime.parse(json['sentAt'] as String),
    reactions: (json['reactions'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>()
        .map(MessageReaction.fromJson)
        .toList(growable: false),
    replyTo: json['replyTo'] == null
        ? null
        : ReplyReference.fromJson(
            (json['replyTo'] as Map).cast<String, dynamic>(),
          ),
    isSystem: json['isSystem'] as bool? ?? false,
  );
}

class ReplyReference {
  const ReplyReference({
    required this.messageId,
    required this.username,
    required this.text,
  });

  final String messageId;
  final String username;
  final String text;

  factory ReplyReference.fromJson(Map<String, dynamic> json) => ReplyReference(
    messageId: json['messageId'] as String,
    username: json['username'] as String,
    text: json['text'] as String,
  );
}

class MessageReaction {
  const MessageReaction({
    required this.emoji,
    required this.count,
    required this.reactedByMe,
  });

  final String emoji;
  final int count;
  final bool reactedByMe;

  factory MessageReaction.fromJson(Map<String, dynamic> json) =>
      MessageReaction(
        emoji: json['emoji'] as String,
        count: json['count'] as int,
        reactedByMe: json['reactedByMe'] as bool? ?? false,
      );
}
