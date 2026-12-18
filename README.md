# SyncRoom

SyncRoom is a Flutter client and standalone Dart server for private, multi-room chat. Users connect to a server, choose or generate a temporary username, create or join rooms, chat in real time, reply to and react to messages, see when others are typing, and see room notices for joins, departures, and username changes. Room creators are marked as hosts; video playback and synchronization are not implemented yet.

## Start the server

From the `server/` directory, run:

```powershell
$env:SYNCROOM_HOST = '0.0.0.0'
$env:SYNCROOM_PORT = '4000'
$env:SYNCROOM_PASSWORD = 'choose-a-private-password'
dart pub get
dart run bin/server.dart
```

The host and port default to `0.0.0.0:4000`. Omit `SYNCROOM_PASSWORD` to allow connections without a password. State is in memory and resets when the server stops; see [server/README.md](server/README.md) for the protocol and TLS deployment note.

## Run the client

From the repository root, run `flutter pub get`, then `flutter run`. Enter `http://localhost:4000` if the server is on the same computer, or the server's LAN address from another device. Use HTTPS when the server is behind a TLS reverse proxy.
