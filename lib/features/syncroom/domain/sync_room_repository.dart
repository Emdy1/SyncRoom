import 'dart:async';

abstract interface class SyncRoomRepository {
  Stream<Map<String, dynamic>> get events;
  Future<void> connect(String address, String username, String password);
  void authenticate(String username, String password);
  void createRoom(String name);
  void joinRoom(String roomId);
  void leaveRoom();
  void sendMessage(String text, {String? replyToMessageId});
  void toggleReaction(String messageId, String emoji);
  void setTyping(bool typing);
  void rename(String username);
  Future<void> disconnect();
  Future<void> dispose();
}
