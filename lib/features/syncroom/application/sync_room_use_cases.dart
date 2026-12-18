import 'dart:async';

import 'package:syncroom/features/syncroom/domain/sync_room_repository.dart';

class SyncRoomUseCases {
  const SyncRoomUseCases(this._repository);

  final SyncRoomRepository _repository;

  Stream<Map<String, dynamic>> get events => _repository.events;

  Future<void> connect(String address, String username, String password) =>
      _repository.connect(address.trim(), username.trim(), password);

  void authenticate(String username, String password) =>
      _repository.authenticate(username.trim(), password);

  void createRoom(String name) {
    final normalized = name.trim();
    if (normalized.isNotEmpty) _repository.createRoom(normalized);
  }

  void joinRoom(String roomId) => _repository.joinRoom(roomId);
  void leaveRoom() => _repository.leaveRoom();

  void sendMessage(String text, {String? replyToMessageId}) {
    final normalized = text.trim();
    if (normalized.isNotEmpty) {
      _repository.sendMessage(normalized, replyToMessageId: replyToMessageId);
    }
  }

  void toggleReaction(String messageId, String emoji) =>
      _repository.toggleReaction(messageId, emoji);

  void setTyping(bool typing) => _repository.setTyping(typing);

  void rename(String username) {
    final normalized = username.trim();
    if (normalized.isNotEmpty) _repository.rename(normalized);
  }

  Future<void> disconnect() => _repository.disconnect();
  Future<void> dispose() => _repository.dispose();
}
