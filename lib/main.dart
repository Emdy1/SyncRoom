import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:syncroom/features/syncroom/application/sync_room_use_cases.dart';
import 'package:syncroom/features/syncroom/data/sync_room_socket_data_source.dart';
import 'package:syncroom/features/syncroom/data/sync_room_repository_impl.dart';
import 'package:syncroom/features/syncroom/presentation/bloc/sync_room_bloc.dart';
import 'package:syncroom/features/syncroom/presentation/pages/sync_room_page.dart';

void main() {
  runApp(const Main());
}

class Main extends StatelessWidget {
  const Main({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: ThemeData.from(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.dark,
        ),
      ),
      debugShowCheckedModeBanner: false,
      home: MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (context) => SyncRoomBloc(
              SyncRoomUseCases(
                SyncRoomRepositoryImpl(SyncRoomSocketDataSource()),
              ),
            ),
          ),
        ],
        child: const SyncRoomPage(),
      ),
    );
  }
}
