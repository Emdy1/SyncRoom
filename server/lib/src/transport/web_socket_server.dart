import 'dart:convert';
import 'dart:io';

import '../application/sync_room_service.dart';
import '../domain/room.dart';

class WebSocketServer {
  WebSocketServer(this.service);

  final SyncRoomService service;
  HttpServer? _httpServer;
  final Set<WebSocket> _sockets = {};
  int _nextConnectionId = 1;
  int? get port => _httpServer?.port;

  Future<void> start({String host = '0.0.0.0', int port = 4000}) async {
    _httpServer = await HttpServer.bind(host, port);
    stdout.writeln('SyncRoom server listening on http://$host:$port');
    _serve(_httpServer!);
  }

  Future<void> _serve(HttpServer server) async {
    await for (final request in server) {
      if (request.uri.path == '/health') {
        request.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'status': 'ok'}));
        await request.response.close();
      } else if (request.uri.path == '/ws' &&
          WebSocketTransformer.isUpgradeRequest(request)) {
        _accept(request);
      } else {
        request.response
          ..statusCode = HttpStatus.notFound
          ..write('Not found');
        await request.response.close();
      }
    }
  }

  Future<void> close() async {
    for (final socket in _sockets.toList()) {
      await socket.close(WebSocketStatus.goingAway, 'Server stopped');
    }
    _sockets.clear();
    await _httpServer?.close(force: true);
  }

  Future<void> _accept(HttpRequest request) async {
    try {
      final socket = await WebSocketTransformer.upgrade(request);
      _sockets.add(socket);
      final id = 'connection-${_nextConnectionId++}';
      final session = UserSession(
        id: id,
        send: (data) {
          if (socket.readyState == WebSocket.open) {
            socket.add(jsonEncode({'version': 1, ...data}));
          }
        },
      );
      service.attach(session);
      socket.listen(
        (message) => service.handleMessage(session, message),
        onDone: () {
          _sockets.remove(socket);
          service.detach(session);
        },
        onError: (_) {
          _sockets.remove(socket);
          service.detach(session);
        },
        cancelOnError: true,
      );
    } catch (error) {
      stderr.writeln('WebSocket connection failed: $error');
      if (request.response.statusCode == HttpStatus.ok) {
        request.response
          ..statusCode = HttpStatus.internalServerError
          ..write('WebSocket connection failed');
        await request.response.close();
      }
    }
  }
}
