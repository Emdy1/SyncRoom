class Room {
  const Room({
    required this.id,
    required this.name,
    required this.hostUsername,
    required this.hostOnline,
    required this.memberCount,
  });

  final String id;
  final String name;
  final String hostUsername;
  final bool hostOnline;
  final int memberCount;

  factory Room.fromJson(Map<String, dynamic> json) => Room(
    id: json['id'] as String,
    name: json['name'] as String,
    hostUsername: json['hostUsername'] as String,
    hostOnline: json['hostOnline'] as bool? ?? false,
    memberCount: json['memberCount'] as int? ?? 0,
  );
}
