import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:syncroom/features/syncroom/domain/chat_message.dart';
import 'package:syncroom/features/syncroom/domain/room.dart';
import 'package:syncroom/features/syncroom/presentation/bloc/sync_room_bloc.dart';
import 'package:syncroom/features/syncroom/presentation/widgets/message_tile_widget.dart';
import 'package:syncroom/features/syncroom/presentation/widgets/rename_username_dialog.dart';

class ChatRoomView extends StatefulWidget {
  const ChatRoomView({required this.state, required this.room, super.key});
  final SyncRoomState state;
  final Room room;

  @override
  State<ChatRoomView> createState() => _ChatRoomViewState();
}

class _ChatRoomViewState extends State<ChatRoomView> {
  final _message = TextEditingController();
  final _messageFocus = FocusNode();
  final _scroll = ScrollController();

  Timer? _typingTimer;

  @override
  void didUpdateWidget(covariant ChatRoomView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final messagesChanged =
        widget.state.messages.length != oldWidget.state.messages.length;
    final replyChanged =
        widget.state.replyingTo?.id != oldWidget.state.replyingTo?.id;

    if (messagesChanged || replyChanged) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scroll.hasClients) return;
        final target = _scroll.position.maxScrollExtent;
        if (messagesChanged) {
          _scroll.animateTo(
            target,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
          );
        } else {
          _scroll.jumpTo(target);
        }
      });
    }
  }

  @override
  void dispose() {
    _typingTimer?.cancel();
    _message.dispose();
    _messageFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        tooltip: 'Back to rooms',
        onPressed: () => context.read<SyncRoomBloc>().add(RoomLeaveRequested()),
        icon: const Icon(Icons.arrow_back),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.room.name, style: Theme.of(context).textTheme.titleLarge),
          Text(
            'Host: ${widget.room.hostUsername}${widget.room.hostOnline ? '' : ' (away)'}',
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'Change username',
          onPressed: () => rename(context, widget.state.username),
          icon: const Icon(Icons.edit),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Center(
            child: GestureDetector(
              onTap: () {
                showDialog(
                  context: context,
                  builder: (context) {
                    return Dialog(
                      child: Center(
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemBuilder: (context, index) {
                            return Text(widget.state.members[index]);
                          },
                          itemCount: widget.state.members.length,
                        ),
                      ),
                    );
                  },
                );
              },
              child: Text('${widget.state.members.length} here'),
            ),
          ),
        ),
      ],
    ),
    body: LayoutBuilder(
      builder: (context, constraints) {
        final playerHeight = min(
          min(constraints.maxWidth, 1000.0) * 9 / 16,
          constraints.maxHeight * 0.48,
        );
        final playerWidth = playerHeight * 16 / 9;

        final hasReply = widget.state.replyingTo != null;
        final hasTyping = widget.state.typingUsers.isNotEmpty;
        final bottomListPadding =
            (hasReply ? 156.0 : 88.0) + (hasTyping ? 24.0 : 0.0);

        return Column(
          children: [
            Center(
              child: SizedBox(
                width: playerWidth,
                height: playerHeight,
                child: Placeholder(),
              ),
            ),
            if (widget.state.error != null)
              MaterialBanner(
                content: Text(widget.state.error!),
                actions: [
                  TextButton(
                    onPressed: () =>
                        context.read<SyncRoomBloc>().add(ErrorDismissed()),
                    child: const Text('Dismiss'),
                  ),
                ],
              ),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: widget.state.messages.isEmpty
                        ? const Center(child: Text('Say hello to the room.'))
                        : ListView.separated(
                            separatorBuilder: (context, index) => SizedBox(
                              height: _sameSender(index, index + 1) ? 2 : 16,
                            ),
                            controller: _scroll,
                            padding: EdgeInsets.fromLTRB(
                              16,
                              16,
                              16,
                              bottomListPadding,
                            ),
                            itemCount: widget.state.messages.length,
                            itemBuilder: (context, index) {
                              final message = widget.state.messages[index];
                              return MessageTile(
                                message: message,
                                mine: message.username == widget.state.username,
                                currentUsername: widget.state.username,
                                sameSenderBefore:
                                    index > 0 &&
                                    _sameSender(index - 1, index) &&
                                    widget
                                        .state
                                        .messages[index - 1]
                                        .reactions
                                        .isEmpty,
                                sameSenderAfter:
                                    index + 1 < widget.state.messages.length &&
                                    _sameSender(index, index + 1) &&
                                    widget
                                        .state
                                        .messages[index]
                                        .reactions
                                        .isEmpty,
                                onReact: (emoji) => context
                                    .read<SyncRoomBloc>()
                                    .add(ChatReactionRequested(message.id, emoji)),
                                onReply: (message) => context
                                    .read<SyncRoomBloc>()
                                    .add(ReplyToMessageRequested(message.id)),
                              );
                            },
                          ),
                  ),
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (hasTyping)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
                            alignment: Alignment.centerLeft,
                            child: Text(
                              widget.state.typingUsers.length == 1
                                  ? '${widget.state.typingUsers.first} is typing...'
                                  : widget.state.typingUsers.length == 2
                                  ? '${widget.state.typingUsers[0]} and ${widget.state.typingUsers[1]} are typing...'
                                  : 'Several people are typing...',
                              style: Theme.of(context).textTheme.labelMedium,
                            ),
                          ),
                        _ComposerSection(
                          controller: _message,
                          focusNode: _messageFocus,
                          replyingTo: widget.state.replyingTo,
                          currentUsername: widget.state.username,
                          onChanged: (value) => _onMessageChanged(context, value),
                          onSend: () => _send(context),
                          onCancelReply: () => context
                              .read<SyncRoomBloc>()
                              .add(ReplyCancelled()),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );

  bool _sameSender(int first, int second) {
    final messages = widget.state.messages;
    final previous = messages[first];
    final next = messages[second];
    return !previous.isSystem &&
        !next.isSystem &&
        previous.username == next.username;
  }

  void _focusInputAfterFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _messageFocus.canRequestFocus) {
        _messageFocus.requestFocus();
      }
    });
  }

  void _send(BuildContext context) {
    final text = _message.text.trim();
    if (text.isEmpty) return;
    _typingTimer?.cancel();
    context.read<SyncRoomBloc>().add(ChatTypingRequested(false));
    context.read<SyncRoomBloc>().add(ChatSendRequested(text));
    _message.clear();
    _focusInputAfterFrame();
  }

  void _onMessageChanged(BuildContext context, String value) {
    _typingTimer?.cancel();
    final typing = value.trim().isNotEmpty;
    context.read<SyncRoomBloc>().add(ChatTypingRequested(typing));
    if (typing) {
      _typingTimer = Timer(const Duration(milliseconds: 1200), () {
        if (mounted) {
          context.read<SyncRoomBloc>().add(ChatTypingRequested(false));
        }
      });
    }
  }
}

class _ComposerSection extends StatelessWidget {
  const _ComposerSection({
    required this.controller,
    required this.focusNode,
    required this.replyingTo,
    required this.currentUsername,
    required this.onChanged,
    required this.onSend,
    required this.onCancelReply,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ChatMessage? replyingTo;
  final String currentUsername;
  final ValueChanged<String> onChanged;
  final VoidCallback onSend;
  final VoidCallback onCancelReply;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final hasReply = replyingTo != null;

    // Distinct full-width rectangle color behind the composer only while replying.
    final bannerColor = colors.surfaceContainerLow;

    return DecoratedBox(
      decoration: hasReply
          ? BoxDecoration(
              color: bannerColor,
              border: Border(
                top: BorderSide(
                  color: colors.outlineVariant.withValues(alpha: 0.2),
                  width: 1,
                ),
              ),
            )
          : const BoxDecoration(color: Colors.transparent),
      child: SizedBox(
        width: double.infinity,
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (replyingTo case final target?)
                _InstagramReplyBanner(
                  replyingTo: target,
                  currentUsername: currentUsername,
                  onCancel: onCancelReply,
                ),
              Padding(
                padding: EdgeInsets.fromLTRB(12, hasReply ? 4 : 8, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: controller,
                        focusNode: focusNode,
                        textInputAction: TextInputAction.send,
                        minLines: 1,
                        maxLines: 4,
                        decoration: InputDecoration(
                          hintText: 'Write a message…',
                          filled: true,
                          fillColor: colors.surfaceContainerHighest,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(28),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(28),
                            borderSide: BorderSide.none,
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(28),
                            borderSide: BorderSide(
                              color: colors.primary.withValues(alpha: 0.45),
                            ),
                          ),
                        ),
                        onChanged: onChanged,
                        onSubmitted: (_) => onSend(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      tooltip: 'Send message',
                      onPressed: onSend,
                      style: IconButton.styleFrom(
                        backgroundColor: colors.primaryContainer,
                        foregroundColor: colors.onPrimaryContainer,
                      ),
                      icon: const Icon(Icons.send_rounded, size: 20),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InstagramReplyBanner extends StatelessWidget {
  const _InstagramReplyBanner({
    required this.replyingTo,
    required this.currentUsername,
    required this.onCancel,
  });

  final ChatMessage replyingTo;
  final String currentUsername;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final isSelf =
        replyingTo.username.toLowerCase() == currentUsername.toLowerCase();
    final label = isSelf ? 'yourself' : replyingTo.username;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Replying to $label',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurface,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  replyingTo.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Cancel reply',
            visualDensity: VisualDensity.compact,
            onPressed: onCancel,
            icon: Icon(Icons.close_rounded, size: 22, color: colors.onSurface),
          ),
        ],
      ),
    );
  }
}