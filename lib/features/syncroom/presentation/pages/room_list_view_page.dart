import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:syncroom/features/syncroom/presentation/bloc/sync_room_bloc.dart';
import 'package:syncroom/features/syncroom/presentation/widgets/create_room_dialog.dart';
import 'package:syncroom/features/syncroom/presentation/widgets/rename_username_dialog.dart';

class RoomListView extends StatelessWidget {
  const RoomListView({required this.state, super.key});
  final SyncRoomState state;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Rooms', style: Theme.of(context).textTheme.titleLarge),
          Text(
            'Connected as ${state.username}',
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'Change username',
          onPressed: () => rename(context, state.username),
          icon: const Icon(Icons.edit),
        ),
        IconButton(
          tooltip: 'Disconnect',
          onPressed: () =>
              context.read<SyncRoomBloc>().add(DisconnectRequested()),
          icon: const Icon(Icons.logout),
        ),
      ],
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => createRoom(context),
      icon: const Icon(Icons.add),
      label: const Text('Create room'),
    ),
    body: Column(
      children: [
        if (state.error != null)
          MaterialBanner(
            content: Text(state.error!),
            actions: [
              TextButton(
                onPressed: () =>
                    context.read<SyncRoomBloc>().add(ErrorDismissed()),
                child: const Text('Dismiss'),
              ),
            ],
          ),
        Expanded(
          child: state.rooms.isEmpty
              ? const Center(
                  child: Text('No rooms yet. Create one to get started.'),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: state.rooms.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final room = state.rooms[index];
                    final availability = room.hostOnline ? 'online' : 'away';
                    return Card(
                      child: ListTile(
                        leading: const CircleAvatar(
                          child: Icon(Icons.forum_outlined),
                        ),
                        title: Text(room.name),
                        subtitle: Text(
                          'Host: ${room.hostUsername} ($availability) - ${room.memberCount} here',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.read<SyncRoomBloc>().add(
                          RoomJoinRequested(room.id),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    ),
  );
}
