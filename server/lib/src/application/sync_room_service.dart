import 'dart:async';
import 'dart:convert';

import '../domain/room.dart';

class SyncRoomService {
  static const allowedReactions = {'👍', '❤️', '😂', '😮', '😢'};

  SyncRoomService({this.password, this.messageHistoryLimit = 100});

  final String? password;
  final int messageHistoryLimit;
  final Map<String, ChatRoom> _rooms = {};
  final Map<String, UserSession> _sessions = {};
  int _nextRoomId = 1;
  int _nextMessageId = 1;

  void attach(UserSession session) {
    _sessions[session.id] = session;
    session.send({
      'type': 'server.info',
      'passwordRequired': password?.isNotEmpty ?? false,
    });
  }

  void handleMessage(UserSession session, Object? raw) {
    if (!_sessions.containsKey(session.id)) return;
    Map<String, dynamic> data;
    try {
      final decoded = jsonDecode(raw as String);
      if (decoded is! Map<String, dynamic>) throw const FormatException();
      data = decoded;
    } catch (_) {
      _error(session, 'invalid_message', 'Send a valid JSON message.');
      return;
    }

    final type = data['type'];
    if (type == 'auth') {
      _authenticate(session, data);
      return;
    }
    if (!session.isAuthenticated) {
      _error(session, 'not_authenticated', 'Connect with a username first.');
      return;
    }

    switch (type) {
      case 'user.rename':
        _rename(session, data['username']);
      case 'room.create':
        _createRoom(session, data['name']);
      case 'room.join':
        _joinRoom(session, data['roomId']);
      case 'room.leave':
        _leaveRoom(session);
      case 'chat.send':
        _sendChat(session, data['text'], data['replyToMessageId']);
      case 'chat.react':
        _toggleReaction(session, data['messageId'], data['emoji']);
      case 'chat.typing':
        _setTyping(session, data['typing'] == true);
      default:
        _error(session, 'unknown_action', 'That action is not supported.');
    }
  }

  void detach(UserSession session) {
    if (_sessions.remove(session.id) == null) return;
    _removeFromRoom(session);
    _broadcastRoomUpdates();
  }

  void _authenticate(UserSession session, Map<String, dynamic> data) {
    final supplied = data['password'];
    if (password?.isNotEmpty == true && supplied != password) {
      if (supplied == null || supplied == '') {
        session.send({'type': 'auth.password_required'});
      } else {
        _error(
          session,
          'invalid_password',
          'The server password is incorrect.',
        );
      }
      return;
    }
    final username = _normalize(data['username']);
    if (username == null) {
      _error(
        session,
        'invalid_username',
        'Username must contain 1 to 24 characters.',
      );
      return;
    }
    if (_sessions.values.any(
      (other) =>
          other.id != session.id &&
          other.username?.toLowerCase() == username.toLowerCase(),
    )) {
      _error(session, 'username_in_use', 'That username is already connected.');
      return;
    }
    session.username = username;
    for (final room in _rooms.values.where(
      (room) => room.hostUsername.toLowerCase() == username.toLowerCase(),
    )) {
      room.hostUsername = username;
      _sendRoomUpdate(room);
    }
    session.send({'type': 'auth.ok', 'username': username});
    _sendRoomList(session);
    _broadcastRoomUpdates();
  }

  void _rename(UserSession session, Object? value) {
    final username = _normalize(value);
    if (username == null) {
      _error(
        session,
        'invalid_username',
        'Username must contain 1 to 24 characters.',
      );
      return;
    }
    if (_sessions.values.any(
      (other) =>
          other.id != session.id &&
          other.username?.toLowerCase() == username.toLowerCase(),
    )) {
      _error(session, 'username_in_use', 'That username is already connected.');
      return;
    }
    final old = session.username;
    session.username = username;
    if (old != null) {
      for (final message in _rooms.values.expand((room) => room.messages)) {
        for (final reactors in message.reactions.values) {
          if (reactors.remove(old)) reactors.add(username);
        }
      }
    }
    final roomId = session.roomId;
    if (old != null && old != username && roomId != null) {
      final room = _rooms[roomId];
      if (room != null) {
        final notice = _addSystemMessage(
          room,
          '$old changed their name to $username',
        );
        _broadcastMessage(room, notice);
      }
    }
    for (final room in _rooms.values.where(
      (room) => room.hostUsername == old,
    )) {
      room.hostUsername = username;
      _sendRoomUpdate(room);
    }
    session.send({'type': 'user.renamed', 'username': username});
    if (roomId != null) _broadcastMembers(roomId);
    _broadcastRoomUpdates();
  }

  void _createRoom(UserSession session, Object? value) {
    final name = _normalize(value, maxLength: 40);
    if (name == null) {
      _error(
        session,
        'invalid_room_name',
        'Room name must contain 1 to 40 characters.',
      );
      return;
    }
    if (_rooms.values.any(
      (room) => room.name.toLowerCase() == name.toLowerCase(),
    )) {
      _error(
        session,
        'room_name_in_use',
        'A room with that name already exists.',
      );
      return;
    }
    final id = 'room-${_nextRoomId++}';
    final room = ChatRoom(id: id, name: name, hostUsername: session.username!);
    _rooms[id] = room;
    _broadcastRoomUpdates();
    _joinRoom(session, id);
  }

  void _joinRoom(UserSession session, Object? roomIdValue) {
    final roomId = roomIdValue is String ? roomIdValue : '';
    final room = _rooms[roomId];
    if (room == null) {
      _error(session, 'room_not_found', 'That room no longer exists.');
      _sendRoomList(session);
      return;
    }
    _removeFromRoom(session);
    session.roomId = room.id;
    room.members.add(session.id);
    session.send({
      'type': 'room.joined',
      'room': _roomJson(room),
      'messages': room.messages
          .map((message) => message.toJson(session.username))
          .toList(growable: false),
      'members': _memberNames(room),
      'typingUsers': _typingNames(room),
    });
    final notice = _addSystemMessage(
      room,
      '${session.username} joined the room',
    );
    _broadcastMessage(room, notice);
    _broadcastMembers(room.id);
    _broadcastRoomUpdates();
  }

  void _leaveRoom(UserSession session) {
    final roomId = session.roomId;
    _removeFromRoom(session);
    session.send({'type': 'room.left'});
    if (roomId != null) {
      _broadcastMembers(roomId);
      _broadcastRoomUpdates();
    }
  }

  void _sendChat(
    UserSession session,
    Object? value, [
    Object? replyToMessageId,
  ]) {
    final text = _normalize(value, maxLength: 2000);
    final roomId = session.roomId;
    final room = roomId == null ? null : _rooms[roomId];
    if (text == null) {
      _error(
        session,
        'invalid_message',
        'Message must contain 1 to 2000 characters.',
      );
      return;
    }
    if (room == null) {
      _error(session, 'not_in_room', 'Join a room before sending messages.');
      return;
    }
    ChatMessage? replyTo;
    if (replyToMessageId != null) {
      if (replyToMessageId is! String) {
        _error(session, 'invalid_reply', 'That reply reference is invalid.');
        return;
      }
      for (final candidate in room.messages) {
        if (candidate.id == replyToMessageId && !candidate.isSystem) {
          replyTo = candidate;
          break;
        }
      }
      if (replyTo == null) {
        _error(
          session,
          'reply_target_not_found',
          'The message you are replying to is no longer available.',
        );
        return;
      }
    }
    final message = ChatMessage(
      id: 'message-${_nextMessageId++}',
      username: session.username!,
      text: text,
      sentAt: DateTime.now().toUtc(),
      replyTo: replyTo == null
          ? null
          : ChatReplyReference(
              messageId: replyTo.id,
              username: replyTo.username,
              text: replyTo.text,
            ),
    );
    room.messages.add(message);
    if (room.messages.length > messageHistoryLimit) room.messages.removeAt(0);
    for (final id in room.members.toList()) {
      final recipient = _sessions[id];
      if (recipient != null) {
        recipient.send({
          'type': 'chat.message',
          'message': message.toJson(recipient.username),
        });
      }
    }
  }

  void _toggleReaction(UserSession session, Object? messageId, Object? emoji) {
    final roomId = session.roomId;
    final room = roomId == null ? null : _rooms[roomId];
    if (room == null || !room.members.contains(session.id)) {
      _error(session, 'not_in_room', 'Join a room before reacting.');
      return;
    }
    if (messageId is! String ||
        emoji is! String ||
        !allowedReactions.contains(emoji)) {
      _error(session, 'invalid_reaction', 'Choose a supported reaction.');
      return;
    }
    ChatMessage? message;
    for (final candidate in room.messages) {
      if (candidate.id == messageId) {
        message = candidate;
        break;
      }
    }
    if (message == null) {
      _error(
        session,
        'message_not_found',
        'That message is no longer available.',
      );
      return;
    }
    if (message.isSystem) {
      _error(session, 'invalid_reaction', 'Room notices cannot be reacted to.');
      return;
    }
    final reactors = message.reactions.putIfAbsent(emoji, () => <String>{});
    if (!reactors.add(session.username!)) {
      reactors.remove(session.username!);
      if (reactors.isEmpty) message.reactions.remove(emoji);
    }
    for (final id in room.members.toList()) {
      final recipient = _sessions[id];
      if (recipient != null) {
        recipient.send({
          'type': 'chat.reactions',
          'messageId': message.id,
          'reactions': message.reactionSummary(recipient.username),
        });
      }
    }
  }

  void _setTyping(UserSession session, bool typing) {
    final roomId = session.roomId;
    final room = roomId == null ? null : _rooms[roomId];
    if (room == null || !room.members.contains(session.id)) return;

    session.typingTimer?.cancel();
    session.typingTimer = null;
    if (!typing) {
      _stopTyping(session);
      return;
    }
    if (!session.isTyping) {
      session.isTyping = true;
      _broadcastTyping(room, session, true);
    }
    session.typingTimer = Timer(const Duration(seconds: 4), () {
      _stopTyping(session);
    });
  }

  void _stopTyping(UserSession session) {
    session.typingTimer?.cancel();
    session.typingTimer = null;
    if (!session.isTyping) return;
    final roomId = session.roomId;
    session.isTyping = false;
    if (roomId != null) {
      final room = _rooms[roomId];
      if (room != null) _broadcastTyping(room, session, false);
    }
  }

  void _broadcastTyping(ChatRoom room, UserSession sender, bool typing) {
    for (final id in room.members.toList()) {
      if (id == sender.id) continue;
      _sessions[id]?.send({
        'type': 'chat.typing_status',
        'username': sender.username,
        'typing': typing,
      });
    }
  }

  void _removeFromRoom(UserSession session) {
    final roomId = session.roomId;
    if (roomId == null) return;
    _stopTyping(session);
    final room = _rooms[roomId];
    room?.members.remove(session.id);
    session.roomId = null;
    if (room != null && session.username != null) {
      final notice = _addSystemMessage(
        room,
        '${session.username} left the room',
      );
      _broadcastMessage(room, notice);
    }
  }

  ChatMessage _addSystemMessage(ChatRoom room, String text) {
    final message = ChatMessage(
      id: 'message-${_nextMessageId++}',
      username: 'SyncRoom',
      text: text,
      sentAt: DateTime.now().toUtc(),
      isSystem: true,
    );
    room.messages.add(message);
    if (room.messages.length > messageHistoryLimit) room.messages.removeAt(0);
    return message;
  }

  void _broadcastMessage(ChatRoom room, ChatMessage message) {
    for (final id in room.members.toList()) {
      final recipient = _sessions[id];
      if (recipient != null) {
        recipient.send({
          'type': 'chat.message',
          'message': message.toJson(recipient.username),
        });
      }
    }
  }

  void _sendRoomList(UserSession session) => session.send({
    'type': 'rooms.list',
    'rooms': _rooms.values.map(_roomJson).toList(growable: false),
  });

  void _broadcastRoomUpdates() {
    for (final session in _sessions.values.where(
      (session) => session.isAuthenticated,
    )) {
      _sendRoomList(session);
    }
    for (final room in _rooms.values) {
      _sendRoomUpdate(room);
    }
  }

  void _sendRoomUpdate(ChatRoom room) {
    for (final session in _sessions.values.where(
      (session) => session.isAuthenticated,
    )) {
      session.send({'type': 'room.updated', 'room': _roomJson(room)});
    }
  }

  void _broadcastMembers(String roomId) {
    final room = _rooms[roomId];
    if (room != null)
      _sendToRoom(room, {
        'type': 'room.members',
        'members': _memberNames(room),
      });
  }

  List<String> _memberNames(ChatRoom room) => room.members
      .map((id) => _sessions[id]?.username)
      .whereType<String>()
      .toList(growable: false);

  List<String> _typingNames(ChatRoom room) => room.members
      .map((id) => _sessions[id])
      .where((session) => session?.isTyping == true)
      .map((session) => session!.username!)
      .toList(growable: false);

  void _sendToRoom(ChatRoom room, Map<String, Object?> message) {
    for (final id in room.members.toList()) {
      _sessions[id]?.send(message);
    }
  }

  Map<String, Object?> _roomJson(ChatRoom room) => {
    'id': room.id,
    'name': room.name,
    'hostUsername': room.hostUsername,
    'hostOnline': _sessions.values.any(
      (session) =>
          session.username?.toLowerCase() == room.hostUsername.toLowerCase(),
    ),
    'memberCount': room.members.length,
  };

  void _error(UserSession session, String code, String message) =>
      session.send({'type': 'error', 'code': code, 'message': message});

  String? _normalize(Object? value, {int maxLength = 24}) {
    if (value is! String) return null;
    final normalized = value.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (normalized.isEmpty ||
        normalized.length > maxLength ||
        normalized.contains(RegExp(r'[\u0000-\u001f]')))
      return null;
    return normalized;
  }
}
