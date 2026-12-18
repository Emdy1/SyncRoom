import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:syncroom/features/syncroom/presentation/bloc/sync_room_bloc.dart';
import 'package:syncroom/features/syncroom/presentation/pages/chat_room_view_page.dart';
import 'package:syncroom/features/syncroom/presentation/pages/connect_view_page.dart';
import 'package:syncroom/features/syncroom/presentation/pages/room_list_view_page.dart';

class SyncRoomPage extends StatelessWidget {
  const SyncRoomPage({super.key});

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<SyncRoomBloc, SyncRoomState>(
        builder: (context, state) {
          if (state.status == SyncRoomStatus.connected) {
            final room = state.activeRoom;
            return room == null
                ? RoomListView(state: state)
                : ChatRoomView(state: state, room: room);
          }
          return const ConnectView();
        },
      );
}
