import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:syncroom/features/syncroom/application/sync_room_use_cases.dart';
import 'package:syncroom/features/syncroom/domain/chat_message.dart';
import 'package:syncroom/features/syncroom/domain/room.dart';

enum SyncRoomStatus {
  disconnected,
  connecting,
  needsPassword,
  connected,
  failure,
}

class SyncRoomState {
  const SyncRoomState({
    this.status = SyncRoomStatus.disconnected,
    this.serverAddress = '',
    this.username = '',
    this.rooms = const [],
    this.activeRoom,
    this.replyingTo,
    this.messages = const [],
    this.members = const [],
    this.typingUsers = const [],
    this.error,
  });

  final SyncRoomStatus status;
  final String serverAddress;
  final String username;
  final List<Room> rooms;
  final Room? activeRoom;
  final ChatMessage? replyingTo;
  final List<ChatMessage> messages;
  final List<String> members;
  final List<String> typingUsers;
  final String? error;

  SyncRoomState copyWith({
    SyncRoomStatus? status,
    String? serverAddress,
    String? username,
    List<Room>? rooms,
    Room? activeRoom,
    bool clearActiveRoom = false,
    ChatMessage? replyingTo,
    bool clearReply = false,
    List<ChatMessage>? messages,
    List<String>? members,
    List<String>? typingUsers,
    String? error,
    bool clearError = false,
  }) => SyncRoomState(
    status: status ?? this.status,
    serverAddress: serverAddress ?? this.serverAddress,
    username: username ?? this.username,
    rooms: rooms ?? this.rooms,
    activeRoom: clearActiveRoom ? null : activeRoom ?? this.activeRoom,
    replyingTo: clearReply ? null : replyingTo ?? this.replyingTo,
    messages: messages ?? this.messages,
    members: members ?? this.members,
    typingUsers: typingUsers ?? this.typingUsers,
    error: clearError ? null : error ?? this.error,
  );
}

sealed class SyncRoomEvent {}

class ConnectRequested extends SyncRoomEvent {
  ConnectRequested(this.address, this.username, {this.password = ''});
  final String address;
  final String username;
  final String password;
}

class PasswordSubmitted extends SyncRoomEvent {
  PasswordSubmitted(this.password);
  final String password;
}

class RoomCreateRequested extends SyncRoomEvent {
  RoomCreateRequested(this.name);
  final String name;
}

class RoomJoinRequested extends SyncRoomEvent {
  RoomJoinRequested(this.roomId);
  final String roomId;
}

class RoomLeaveRequested extends SyncRoomEvent {}

class ChatSendRequested extends SyncRoomEvent {
  ChatSendRequested(this.text);
  final String text;
}

class ReplyToMessageRequested extends SyncRoomEvent {
  ReplyToMessageRequested(this.messageId);
  final String messageId;
}

class ReplyCancelled extends SyncRoomEvent {}

class ChatReactionRequested extends SyncRoomEvent {
  ChatReactionRequested(this.messageId, this.emoji);
  final String messageId;
  final String emoji;
}

class ChatTypingRequested extends SyncRoomEvent {
  ChatTypingRequested(this.typing);
  final bool typing;
}

class UsernameChangeRequested extends SyncRoomEvent {
  UsernameChangeRequested(this.username);
  final String username;
}

class DisconnectRequested extends SyncRoomEvent {}

class ErrorDismissed extends SyncRoomEvent {}

class _ServerEventReceived extends SyncRoomEvent {
  _ServerEventReceived(this.value);
  final Map<String, dynamic> value;
}

class SyncRoomBloc extends Bloc<SyncRoomEvent, SyncRoomState> {
  SyncRoomBloc(this._actions) : super(const SyncRoomState()) {
    on<ConnectRequested>(_connect);
    on<PasswordSubmitted>(_submitPassword);
    on<RoomCreateRequested>((event, _) => _actions.createRoom(event.name));
    on<RoomJoinRequested>((event, _) => _actions.joinRoom(event.roomId));
    on<RoomLeaveRequested>((_, emit) {
      _actions.leaveRoom();
      emit(
        state.copyWith(
          clearActiveRoom: true,
          clearReply: true,
          messages: const [],
          members: const [],
        ),
      );
    });
    on<ChatSendRequested>(_sendChat);
    on<ReplyToMessageRequested>((event, emit) {
      for (final message in state.messages) {
        if (message.id == event.messageId) {
          emit(state.copyWith(replyingTo: message));
          return;
        }
      }
    });
    on<ReplyCancelled>((_, emit) => emit(state.copyWith(clearReply: true)));
    on<ChatReactionRequested>(
      (event, _) => _actions.toggleReaction(event.messageId, event.emoji),
    );
    on<ChatTypingRequested>((event, _) => _actions.setTyping(event.typing));
    on<UsernameChangeRequested>(_changeUsername);
    on<DisconnectRequested>((_, emit) async {
      await _actions.disconnect();
      emit(const SyncRoomState());
    });
    on<ErrorDismissed>((_, emit) => emit(state.copyWith(clearError: true)));
    on<_ServerEventReceived>(_handleServerEvent);
    _subscription = _actions.events.listen(
      (event) => add(_ServerEventReceived(event)),
    );
  }

  final SyncRoomUseCases _actions;
  late final StreamSubscription<Map<String, dynamic>> _subscription;

  Future<void> _connect(
    ConnectRequested event,
    Emitter<SyncRoomState> emit,
  ) async {
    final name = event.username.trim();
    if (name.isEmpty) {
      emit(
        state.copyWith(
          status: SyncRoomStatus.failure,
          error: 'Enter a username.',
        ),
      );
      return;
    }
    emit(
      SyncRoomState(
        status: SyncRoomStatus.connecting,
        serverAddress: event.address.trim(),
        username: name,
      ),
    );
    try {
      await _actions.connect(event.address.trim(), name, event.password);
    } on FormatException catch (error) {
      emit(
        state.copyWith(status: SyncRoomStatus.failure, error: error.message),
      );
    } catch (error) {
      emit(
        state.copyWith(status: SyncRoomStatus.failure, error: error.toString()),
      );
    }
  }

  void _sendChat(ChatSendRequested event, Emitter<SyncRoomState> emit) {
    final text = event.text.trim();
    if (text.isEmpty) return;
    _actions.sendMessage(text, replyToMessageId: state.replyingTo?.id);
    emit(state.copyWith(clearReply: true));
  }

  void _submitPassword(PasswordSubmitted event, Emitter<SyncRoomState> emit) {
    _actions.authenticate(state.username, event.password);
    emit(state.copyWith(status: SyncRoomStatus.connecting, clearError: true));
  }

  void _changeUsername(
    UsernameChangeRequested event,
    Emitter<SyncRoomState> emit,
  ) {
    final username = event.username.trim();
    _actions.rename(username);
  }

  void _handleServerEvent(
    _ServerEventReceived event,
    Emitter<SyncRoomState> emit,
  ) {
    final data = event.value;
    switch (data['type']) {
      case 'server.info':
        if (data['passwordRequired'] == true) {
          emit(state.copyWith(status: SyncRoomStatus.needsPassword));
        }
      case 'auth.ok':
        emit(
          state.copyWith(
            status: SyncRoomStatus.connected,
            username: data['username'] as String? ?? state.username,
            clearError: true,
          ),
        );
      case 'rooms.list':
        final items = (data['rooms'] as List<dynamic>? ?? const [])
            .cast<Map<String, dynamic>>()
            .map(Room.fromJson)
            .toList(growable: false);
        emit(state.copyWith(rooms: items));
      case 'room.joined':
        final roomData = (data['room'] as Map).cast<String, dynamic>();
        final history = (data['messages'] as List<dynamic>? ?? const [])
            .cast<Map<String, dynamic>>()
            .map(ChatMessage.fromJson)
            .toList(growable: false);
        emit(
          state.copyWith(
            activeRoom: Room.fromJson(roomData),
            messages: history,
            members: (data['members'] as List<dynamic>? ?? const [])
                .cast<String>(),
            typingUsers: (data['typingUsers'] as List<dynamic>? ?? const [])
                .cast<String>(),
          ),
        );
      case 'room.members':
        emit(
          state.copyWith(
            members: (data['members'] as List<dynamic>? ?? const [])
                .cast<String>(),
          ),
        );
      case 'room.updated':
        final updated = Room.fromJson(
          (data['room'] as Map).cast<String, dynamic>(),
        );
        emit(
          state.copyWith(
            rooms: [
              for (final room in state.rooms)
                if (room.id == updated.id) updated else room,
            ],
            activeRoom: state.activeRoom?.id == updated.id
                ? updated
                : state.activeRoom,
          ),
        );
      case 'chat.message':
        final message = ChatMessage.fromJson(
          (data['message'] as Map).cast<String, dynamic>(),
        );
        emit(state.copyWith(messages: [...state.messages, message]));
      case 'chat.reactions':
        final messageId = data['messageId'] as String;
        final reactions = (data['reactions'] as List<dynamic>? ?? const [])
            .cast<Map<String, dynamic>>()
            .map(MessageReaction.fromJson)
            .toList(growable: false);
        emit(
          state.copyWith(
            messages: [
              for (final message in state.messages)
                if (message.id == messageId)
                  message.copyWith(reactions: reactions)
                else
                  message,
            ],
          ),
        );
      case 'chat.typing_status':
        final username = data['username'] as String?;
        if (username == null || username == state.username) break;
        final users = state.typingUsers.toSet();
        if (data['typing'] == true) {
          users.add(username);
        } else {
          users.remove(username);
        }
        emit(state.copyWith(typingUsers: users.toList(growable: false)));
      case 'user.renamed':
        emit(state.copyWith(username: data['username'] as String));
      case 'room.left':
        emit(
          state.copyWith(
            clearActiveRoom: true,
            clearReply: true,
            messages: const [],
            members: const [],
            typingUsers: const [],
          ),
        );
      case 'auth.password_required':
        emit(
          state.copyWith(
            status: SyncRoomStatus.needsPassword,
            clearError: true,
          ),
        );
      case 'error':
        final message =
            data['message'] as String? ?? 'The server rejected the request.';
        final code = data['code'] as String?;
        emit(
          state.copyWith(
            status: code == 'invalid_password'
                ? SyncRoomStatus.needsPassword
                : code == 'not_authenticated'
                ? SyncRoomStatus.disconnected
                : state.status == SyncRoomStatus.connecting
                ? SyncRoomStatus.failure
                : state.status,
            error: message,
          ),
        );
      case 'connection.error':
        emit(
          state.copyWith(
            status: SyncRoomStatus.failure,
            error: data['message'] as String?,
          ),
        );
      case 'connection.closed':
        emit(
          state.copyWith(
            status: SyncRoomStatus.disconnected,
            clearActiveRoom: true,
            clearReply: true,
            messages: const [],
            members: const [],
            typingUsers: const [],
          ),
        );
    }
  }

  @override
  Future<void> close() async {
    await _subscription.cancel();
    await _actions.dispose();
    await super.close();
  }
}
