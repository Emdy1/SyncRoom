import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:syncroom_server/src/application/sync_room_service.dart';
import 'package:syncroom_server/src/transport/web_socket_server.dart';
import 'package:test/test.dart';

void main() {
  late WebSocketServer server;
  late WebSocket hostSocket;
  late WebSocket guestSocket;
  late _SocketClient host;
  late _SocketClient guest;

  setUp(() async {
    server = WebSocketServer(SyncRoomService());
    await server.start(host: '127.0.0.1', port: 0);
    hostSocket = await WebSocket.connect('ws://127.0.0.1:${server.port}/ws');
    guestSocket = await WebSocket.connect('ws://127.0.0.1:${server.port}/ws');
    host = _SocketClient(hostSocket);
    guest = _SocketClient(guestSocket);
  });

  tearDown(() async {
    await hostSocket.close();
    await guestSocket.close();
    await server.close();
    await host.dispose();
    await guest.dispose();
  });

  test('health endpoint responds and two clients share room chat', () async {
    final http = HttpClient();
    final request = await http.getUrl(
      Uri.parse('http://127.0.0.1:${server.port}/health'),
    );
    final response = await request.close();
    expect(response.statusCode, HttpStatus.ok);
    expect(jsonDecode(await response.transform(utf8.decoder).join()), {
      'status': 'ok',
    });
    http.close(force: true);

    host.send({'type': 'auth', 'username': 'Host'});
    expect((await host.waitFor('auth.ok'))['username'], 'Host');
    host.send({'type': 'room.create', 'name': 'Shared room'});
    final createdRoom = (await host.waitFor('room.joined'))['room'] as Map;

    guest.send({'type': 'auth', 'username': 'Guest'});
    await guest.waitFor('auth.ok');
    final rooms = await guest.waitFor('rooms.list');
    expect((rooms['rooms'] as List).single['name'], 'Shared room');

    guest.send({'type': 'room.join', 'roomId': createdRoom['id']});
    await guest.waitFor('room.joined');
    host.send({'type': 'chat.send', 'text': 'Hello from the host'});
    final message = await guest.waitFor('chat.message');
    expect((message['message'] as Map)['text'], 'Hello from the host');
  });
}

class _SocketClient {
  _SocketClient(this._socket) {
    final socket = _socket;
    socket.listen(
      (value) => _events.add(
        (jsonDecode(value as String) as Map).cast<String, dynamic>(),
      ),
    );
  }

  final WebSocket _socket;
  final StreamController<Map<String, dynamic>> _events =
      StreamController.broadcast();

  void send(Map<String, Object?> message) =>
      _socket.add(jsonEncode({'version': 1, ...message}));

  Future<Map<String, dynamic>> waitFor(String type) =>
      _events.stream.firstWhere((event) => event['type'] == type);

  Future<void> dispose() => _events.close();
}
