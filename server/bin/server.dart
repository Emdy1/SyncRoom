import 'dart:io';

import 'package:syncroom_server/src/application/sync_room_service.dart';
import 'package:syncroom_server/src/transport/web_socket_server.dart';

Future<void> main() async {
  final host = Platform.environment['SYNCROOM_HOST'] ?? '0.0.0.0';
  final port =
      int.tryParse(Platform.environment['SYNCROOM_PORT'] ?? '') ?? 4000;
  final password = Platform.environment['SYNCROOM_PASSWORD'];
  final service = SyncRoomService(
    password: password?.isEmpty == true ? null : password,
  );
  final server = WebSocketServer(service);

  ProcessSignal.sigint.watch().listen((_) async {
    await server.close();
    exit(0);
  });
  await server.start(host: host, port: port);
}
