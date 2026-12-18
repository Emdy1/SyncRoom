# SyncRoom server

Standalone Dart WebSocket server for the SyncRoom Flutter client. Rooms and the most recent 100 messages per room live in memory and are cleared when the process stops.

## Run

From this directory, set optional environment variables and start the server:

```powershell
$env:SYNCROOM_HOST = '0.0.0.0'
$env:SYNCROOM_PORT = '4000'
$env:SYNCROOM_PASSWORD = 'choose-a-private-password'
dart pub get
dart run bin/server.dart
```

`SYNCROOM_HOST` defaults to `0.0.0.0`; `SYNCROOM_PORT` defaults to `4000`; omit `SYNCROOM_PASSWORD` for an unprotected server. The health check is `http://<server>:4000/health`, and clients use `http://<server>:4000` (or HTTPS when TLS terminates in front of the server).

This initial server is intended for a trusted private network. Put it behind a TLS reverse proxy before exposing it publicly.

## WebSocket protocol

Connect to `/ws`. Messages are JSON objects with `version: 1` and a `type` field. The client authenticates with `auth` and then uses `user.rename`, `room.create`, `room.join`, `room.leave`, `chat.send`, `chat.react`, and `chat.typing`. `chat.send` can include `replyToMessageId` to quote a message in the same room. The server sends `server.info`, `auth.ok`, `rooms.list`, `room.updated`, `room.joined`, `room.members`, `chat.message`, `chat.reactions`, `chat.typing_status`, and structured `error` events. `chat.message` includes `isSystem` for centered room notices such as joins, departures, and username changes. Typing indicators expire automatically if a client disconnects or stops sending typing updates.
