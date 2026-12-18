import 'package:syncroom_server/syncroom_server.dart';
import 'package:test/test.dart';

void main() {
  group('SyncRoomService', () {
    test('challenges for a password and rejects an incorrect one', () {
      final service = SyncRoomService(password: 'secret');
      final client = _Client('one');
      service.attach(client.session);
      expect(client.last('server.info')['passwordRequired'], isTrue);

      service.handleMessage(client.session, '{"type":"auth","username":"A"}');
      expect(client.last('auth.password_required'), isNotNull);
      service.handleMessage(
        client.session,
        '{"type":"auth","username":"A","password":"wrong"}',
      );
      expect(client.last('error')['code'], 'invalid_password');
      service.handleMessage(
        client.session,
        '{"type":"auth","username":"A","password":"secret"}',
      );
      expect(client.last('auth.ok')['username'], 'A');
    });

    test('room creator can disconnect and reclaim host status by username', () {
      final service = SyncRoomService();
      final host = _Client('host');
      service.attach(host.session);
      _auth(service, host, 'Mira');
      service.handleMessage(
        host.session,
        '{"type":"room.create","name":"Watch Party"}',
      );
      final roomId = (host.last('room.joined')['room'] as Map)['id'] as String;

      service.detach(host.session);
      final guest = _Client('guest');
      service.attach(guest.session);
      _auth(service, guest, 'Guest');
      var room = (guest.last('rooms.list')['rooms'] as List).single as Map;
      expect(room['hostOnline'], isFalse);

      final returningHost = _Client('host-again');
      service.attach(returningHost.session);
      _auth(service, returningHost, 'Mira');
      room = (returningHost.last('rooms.list')['rooms'] as List).single as Map;
      expect(room['hostOnline'], isTrue);
      expect(room['id'], roomId);
    });

    test('keeps only the configured recent chat history', () {
      final service = SyncRoomService(messageHistoryLimit: 3);
      final host = _Client('host');
      service.attach(host.session);
      _auth(service, host, 'Mira');
      service.handleMessage(
        host.session,
        '{"type":"room.create","name":"Chat"}',
      );
      for (var index = 0; index < 4; index++) {
        service.handleMessage(
          host.session,
          '{"type":"chat.send","text":"message $index"}',
        );
      }

      final guest = _Client('guest');
      service.attach(guest.session);
      _auth(service, guest, 'Guest');
      service.handleMessage(
        guest.session,
        '{"type":"room.join","roomId":"room-1"}',
      );
      final messages = guest.last('room.joined')['messages'] as List;
      expect(messages, hasLength(3));
      expect(messages.map((message) => (message as Map)['text']), [
        'message 1',
        'message 2',
        'message 3',
      ]);
    });

    test('rejects duplicate connected usernames', () {
      final service = SyncRoomService();
      final first = _Client('first');
      final second = _Client('second');
      service.attach(first.session);
      service.attach(second.session);
      _auth(service, first, 'Mira');
      _auth(service, second, 'mira');
      expect(second.last('error')['code'], 'username_in_use');
    });
  });
}

void _auth(SyncRoomService service, _Client client, String username) => service
    .handleMessage(client.session, '{"type":"auth","username":"$username"}');

class _Client {
  _Client(String id) {
    session = UserSession(id: id, send: events.add);
  }

  late final UserSession session;
  final List<Map<String, Object?>> events = [];

  Map<String, dynamic> last(String type) => events
      .where((event) => event['type'] == type)
      .last
      .cast<String, dynamic>();
}
