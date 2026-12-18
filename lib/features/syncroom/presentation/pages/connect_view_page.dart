import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:syncroom/features/syncroom/presentation/bloc/sync_room_bloc.dart';

class ConnectView extends StatefulWidget {
  const ConnectView({super.key});

  @override
  State<ConnectView> createState() => _ConnectViewState();
}

class _ConnectViewState extends State<ConnectView> {
  final _server = TextEditingController(text: 'http://localhost:4000');
  final _username = TextEditingController();
  final _password = TextEditingController();

  @override
  void initState() {
    super.initState();
    _username.text = _randomUsername();
  }

  String _randomUsername() {
    const adjectives = ['Quiet', 'Cosmic', 'Sunny', 'Swift', 'Cozy', 'Blue'];
    const nouns = ['Comet', 'Panda', 'Fox', 'Otter', 'Mango', 'Raven'];
    final random = Random();
    return '${adjectives[random.nextInt(adjectives.length)]}${nouns[random.nextInt(nouns.length)]}${random.nextInt(90) + 10}';
  }

  @override
  void dispose() {
    _server.dispose();
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('SyncRoom')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(24),
          children: [
            const Icon(Icons.forum_outlined, size: 64),
            const SizedBox(height: 16),
            Text(
              'Join a SyncRoom server',
              style: Theme.of(context).textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 28),
            TextField(
              controller: _server,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'Server address',
                hintText: 'http://192.168.1.25:4000',
                prefixIcon: Icon(Icons.dns_outlined),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _username,
              textInputAction: TextInputAction.next,
              maxLength: 24,
              decoration: InputDecoration(
                labelText: 'Username',
                prefixIcon: const Icon(Icons.person_outline),
                suffixIcon: IconButton(
                  tooltip: 'Generate a random username',
                  onPressed: () =>
                      setState(() => _username.text = _randomUsername()),
                  icon: const Icon(Icons.casino_outlined),
                ),
              ),
            ),
            if (context.select(
              (SyncRoomBloc bloc) =>
                  bloc.state.status == SyncRoomStatus.needsPassword,
            )) ...[
              const SizedBox(height: 8),
              TextField(
                controller: _password,
                obscureText: true,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: 'Server password',
                  prefixIcon: Icon(Icons.password),
                ),
                onSubmitted: (_) => _connect(context),
              ),
            ],
            if (context.select((SyncRoomBloc bloc) => bloc.state.error)
                case final String error) ...[
              const SizedBox(height: 8),
              Text(
                error,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 20),
            BlocBuilder<SyncRoomBloc, SyncRoomState>(
              builder: (context, state) => FilledButton.icon(
                onPressed: state.status == SyncRoomStatus.connecting
                    ? null
                    : () => _connect(context),
                icon: state.status == SyncRoomStatus.connecting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.login),
                label: Text(
                  state.status == SyncRoomStatus.connecting
                      ? 'Connecting…'
                      : state.status == SyncRoomStatus.needsPassword
                      ? 'Enter password'
                      : 'Connect',
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  void _connect(BuildContext context) {
    final bloc = context.read<SyncRoomBloc>();
    if (bloc.state.status == SyncRoomStatus.needsPassword) {
      bloc.add(PasswordSubmitted(_password.text));
    } else {
      bloc.add(
        ConnectRequested(
          _server.text,
          _username.text,
          password: _password.text,
        ),
      );
    }
  }
}
