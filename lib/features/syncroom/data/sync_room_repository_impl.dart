import 'dart:async';

import 'package:syncroom/features/syncroom/data/sync_room_socket_data_source.dart';
import 'package:syncroom/features/syncroom/domain/sync_room_repository.dart';

class SyncRoomRepositoryImpl implements SyncRoomRepository {
  SyncRoomRepositoryImpl(this._source);

  final SyncRoomSocketDataSource _source;
  final StreamController<Map<String, dynamic>> _events =
      StreamController<Map<String, dynamic>>.broadcast();
  StreamSubscription<Map<String, dynamic>>? _subscription;

  @override
  Stream<Map<String, dynamic>> get events => _events.stream;

  @override
  Future<void> connect(String address, String username, String password) async {
    await disconnect();
    final stream = _source.connect(address, username, password);
    _subscription = stream.listen(
      _events.add,
      onError: (Object error, StackTrace stack) => _events.add({
        'type': 'connection.error',
        'message': error.toString(),
      }),
      onDone: () => _events.add({'type': 'connection.closed'}),
    );
  }

  @override
  void authenticate(String username, String password) =>
      _source.authenticate(username, password);
  @override
  void createRoom(String name) => _source.createRoom(name);
  @override
  void joinRoom(String roomId) => _source.joinRoom(roomId);
  @override
  void leaveRoom() => _source.leaveRoom();
  @override
  void sendMessage(String text, {String? replyToMessageId}) =>
      _source.sendMessage(text, replyToMessageId: replyToMessageId);
  @override
  void toggleReaction(String messageId, String emoji) =>
      _source.toggleReaction(messageId, emoji);
  @override
  void setTyping(bool typing) => _source.setTyping(typing);
  @override
  void rename(String username) => _source.rename(username);

  @override
  Future<void> disconnect() async {
    await _subscription?.cancel();
    _subscription = null;
    await _source.disconnect();
  }

  @override
  Future<void> dispose() async {
    await disconnect();
    await _events.close();
  }
}
