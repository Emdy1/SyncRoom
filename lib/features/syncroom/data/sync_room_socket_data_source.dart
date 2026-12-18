import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

class SyncRoomSocketDataSource {
  WebSocketChannel? _channel;

  Stream<Map<String, dynamic>> connect(
    String address,
    String username,
    String password,
  ) {
    final uri = _webSocketUri(address);
    final channel = WebSocketChannel.connect(uri);
    _channel = channel;
    unawaited(_authenticateWhenReady(channel, username, password));
    return channel.stream.map((event) {
      final decoded = jsonDecode(event as String);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Invalid server message.');
      }
      return decoded;
    });
  }

  Future<void> _authenticateWhenReady(
    WebSocketChannel channel,
    String username,
    String password,
  ) async {
    try {
      await channel.ready;
      if (identical(_channel, channel)) {
        _send({'type': 'auth', 'username': username, 'password': password});
      }
    } catch (_) {
      // The channel stream reports connection failures to the repository.
    }
  }

  void authenticate(String username, String password) =>
      _send({'type': 'auth', 'username': username, 'password': password});

  void createRoom(String name) => _send({'type': 'room.create', 'name': name});
  void joinRoom(String roomId) =>
      _send({'type': 'room.join', 'roomId': roomId});
  void leaveRoom() => _send({'type': 'room.leave'});
  void sendMessage(String text, {String? replyToMessageId}) => _send({
    'type': 'chat.send',
    'text': text,
    if (replyToMessageId != null) 'replyToMessageId': replyToMessageId,
  });
  void toggleReaction(String messageId, String emoji) =>
      _send({'type': 'chat.react', 'messageId': messageId, 'emoji': emoji});
  void setTyping(bool typing) =>
      _send({'type': 'chat.typing', 'typing': typing});
  void rename(String username) =>
      _send({'type': 'user.rename', 'username': username});

  Future<void> disconnect() async {
    final channel = _channel;
    _channel = null;
    await channel?.sink.close();
  }

  void _send(Map<String, dynamic> message) {
    _channel?.sink.add(jsonEncode({'version': 1, ...message}));
  }

  Uri _webSocketUri(String address) {
    var uri = Uri.parse(address.trim());
    if (uri.scheme == 'http') {
      uri = uri.replace(scheme: 'ws');
    } else if (uri.scheme == 'https') {
      uri = uri.replace(scheme: 'wss');
    } else if (uri.scheme != 'ws' && uri.scheme != 'wss') {
      throw const FormatException('Use an http:// or https:// server address.');
    }
    final path = uri.path.isEmpty || uri.path == '/'
        ? '/ws'
        : uri.path.endsWith('/ws')
        ? uri.path
        : '${uri.path}/ws';
    return uri.replace(path: path);
  }
}
