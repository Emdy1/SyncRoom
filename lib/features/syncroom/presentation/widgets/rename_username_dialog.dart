import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:syncroom/features/syncroom/presentation/bloc/sync_room_bloc.dart';

Future<void> rename(BuildContext context, String current) async {
  final controller = TextEditingController(text: current);
  final username = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Change username'),
      content: TextField(
        controller: controller,
        autofocus: true,
        maxLength: 24,
        decoration: const InputDecoration(labelText: 'Username'),
        onSubmitted: (value) => Navigator.pop(context, value),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, controller.text),
          child: const Text('Save'),
        ),
      ],
    ),
  );
  controller.dispose();
  if (username != null && context.mounted) {
    context.read<SyncRoomBloc>().add(UsernameChangeRequested(username));
  }
}
