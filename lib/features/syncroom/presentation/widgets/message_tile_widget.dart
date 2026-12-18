import 'package:flutter/material.dart';
import 'package:syncroom/features/syncroom/domain/chat_message.dart';
import 'package:syncroom/features/syncroom/presentation/widgets/reaction_pill_widget.dart';

class MessageTile extends StatefulWidget {
  const MessageTile({
    super.key,
    required this.message,
    required this.mine,
    this.currentUsername,
    this.sameSenderBefore = false,
    this.sameSenderAfter = false,
    required this.onReact,
    required this.onReply,
  });

  final ChatMessage message;
  final bool mine;

  /// Used to accurately word "replied to you" when [currentUsername] is provided.
  final String? currentUsername;
  final bool sameSenderBefore;
  final bool sameSenderAfter;
  final ValueChanged<String> onReact;
  final ValueChanged<ChatMessage> onReply;

  @override
  State<MessageTile> createState() => MessageTileState();
}

class MessageTileState extends State<MessageTile> {
  static const reactionOptions = [
    '\u{1F44D}',
    '\u2764\uFE0F',
    '\u{1F602}',
    '\u{1F62E}',
    '\u{1F622}',
  ];

  static const _swipeMax = 58.0;
  static const _swipeTrigger = 42.0;
  static const _indicatorWidth = 56.0;

  final LayerLink _bubbleLink = LayerLink();
  final OverlayPortalController _pickerController = OverlayPortalController();

  double _swipeOffset = 0;

  void _openPicker() {
    if (!_pickerController.isShowing) {
      _pickerController.show();
    }
  }

  void _closePicker() {
    if (_pickerController.isShowing) {
      _pickerController.hide();
    }
  }

  @override
  void didUpdateWidget(covariant MessageTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.message.id != widget.message.id) {
      _closePicker();
    }
  }

  @override
  void dispose() {
    _closePicker();
    super.dispose();
  }

  bool _shouldPlacePickerBelow(BuildContext context) {
    const pickerHeight = 48.0;
    const gap = 8.0;
    final renderBox = context.findRenderObject() as RenderBox?;
    final topY = renderBox?.localToGlobal(Offset.zero).dy ?? 0.0;
    return topY < (pickerHeight + gap + 24);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    if (widget.message.isSystem) {
      return _SystemMessageTile(text: widget.message.text);
    }

    final showName = !widget.sameSenderBefore && widget.message.replyTo == null;
    final swipeProgress = (_swipeOffset / _swipeTrigger).clamp(0.0, 1.0);

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragUpdate: (details) {
        _closePicker();
        setState(() {
          final delta = widget.mine ? -details.delta.dx : details.delta.dx;
          _swipeOffset = (_swipeOffset + delta).clamp(0.0, _swipeMax);
        });
      },
      onHorizontalDragEnd: (_) {
        final shouldReply = _swipeOffset >= _swipeTrigger;
        setState(() => _swipeOffset = 0);
        if (shouldReply) widget.onReply(widget.message);
      },
      onHorizontalDragCancel: () => setState(() => _swipeOffset = 0),
      child: Align(
        alignment: widget.mine ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Transform.translate(
            offset: Offset(widget.mine ? -_swipeOffset : _swipeOffset, 0),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                OverlayPortal(
                  controller: _pickerController,
                  overlayChildBuilder: (_) => _ReactionPickerOverlay(
                    link: _bubbleLink,
                    mine: widget.mine,
                    placeBelow: _shouldPlacePickerBelow(context),
                    colors: colors,
                    options: reactionOptions,
                    onSelect: (emoji) {
                      widget.onReact(emoji);
                      _closePicker();
                    },
                    onDismiss: _closePicker,
                  ),
                  child: CompositedTransformTarget(
                    link: _bubbleLink,
                    child: GestureDetector(
                      onLongPress: _openPicker,
                      onTap: _closePicker,
                      child: _MessageBubbleColumn(
                        message: widget.message,
                        mine: widget.mine,
                        currentUsername: widget.currentUsername,
                        showName: showName,
                        sameSenderBefore: widget.sameSenderBefore,
                        sameSenderAfter: widget.sameSenderAfter,
                        onReact: widget.onReact,
                      ),
                    ),
                  ),
                ),
                _SwipeReplyIndicator(
                  mine: widget.mine,
                  width: _indicatorWidth,
                  progress: swipeProgress,
                  sentAt: widget.message.sentAt,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SystemMessageTile extends StatelessWidget {
  const _SystemMessageTile({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 16),
      child: Center(
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: colors.onSurfaceVariant.withValues(alpha: 0.72),
            fontStyle: FontStyle.italic,
          ),
        ),
      ),
    );
  }
}

class _MessageBubbleColumn extends StatelessWidget {
  const _MessageBubbleColumn({
    required this.message,
    required this.mine,
    required this.currentUsername,
    required this.showName,
    required this.sameSenderBefore,
    required this.sameSenderAfter,
    required this.onReact,
  });

  final ChatMessage message;
  final bool mine;
  final String? currentUsername;
  final bool showName;
  final bool sameSenderBefore;
  final bool sameSenderAfter;
  final ValueChanged<String> onReact;

  BorderRadius _bubbleRadius() {
    return BorderRadius.only(
      topLeft: Radius.circular(!mine && sameSenderBefore ? 6 : 20),
      topRight: Radius.circular(mine && sameSenderBefore ? 6 : 20),
      bottomLeft: Radius.circular(
        !mine && (sameSenderAfter || !sameSenderBefore) ? 6 : 20,
      ),
      bottomRight: Radius.circular(
        mine && (sameSenderAfter || !sameSenderBefore) ? 6 : 20,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final bubbleColor = mine
        ? colors.primaryContainer
        : colors.surfaceContainerHigh;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: mine
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        if (message.replyTo case final replyTo?)
          _ReplyBlock(
            mine: mine,
            senderName: message.username,
            currentUsername: currentUsername,
            targetName: replyTo.username,
            targetText: replyTo.text,
          ),
        Stack(
          alignment: mine ? Alignment.topRight : Alignment.topLeft,
          clipBehavior: Clip.none,
          children: [
            if (showName && !mine)
              Padding(
                padding: EdgeInsets.only(
                  right: mine ? 5 : 0,
                  left: mine ? 0 : 5,
                ),
                child: Text(
                  message.username,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            Padding(
              padding: EdgeInsets.only(
                top: showName && !mine ? 22 : 0,
                bottom: message.reactions.isNotEmpty ? 18 : 0,
              ),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                decoration: BoxDecoration(
                  color: bubbleColor,
                  borderRadius: _bubbleRadius(),
                  // border: Border.all(
                  //   color: mine
                  //       ? colors.primary.withValues(alpha: 0.35)
                  //       : colors.outlineVariant.withValues(alpha: 0.35),
                  // ),
                ),
                padding: const EdgeInsets.fromLTRB(15, 11, 15, 12),
                child: SelectableText(message.text),
              ),
            ),
            if (message.reactions.isNotEmpty)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 28,
                child: OverflowBox(
                  maxWidth: double.infinity,
                  alignment: mine
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Row(
                      mainAxisSize: MainAxisSize.max,
                      children: [
                        ReactionPill(
                          reactions: [
                            for (final r in message.reactions)
                              (
                                emoji: r.emoji,
                                count: r.count,
                                reactedByMe: r.reactedByMe,
                              ),
                          ],
                          onTap: onReact,
                          ringColor: Theme.of(context).scaffoldBackgroundColor,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _ReplyBlock extends StatelessWidget {
  const _ReplyBlock({
    required this.mine,
    required this.senderName,
    required this.currentUsername,
    required this.targetName,
    required this.targetText,
  });

  final bool mine;
  final String senderName;
  final String? currentUsername;
  final String targetName;
  final String targetText;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final sameAsSender = targetName == senderName;
    final targetIsMe = currentUsername != null
        ? targetName.toLowerCase() == currentUsername!.toLowerCase()
        : sameAsSender && mine;

    final replier = mine ? 'You' : senderName;
    final target = sameAsSender
        ? (mine ? 'yourself' : 'themselves')
        : (targetIsMe ? 'you' : targetName);

    final quoteColor = targetIsMe
        ? colors.primaryContainer
        : colors.surfaceContainerHigh;

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: mine
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 3, 6, 6),
            child: Text(
              '$replier replied to $target',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
            ),
          ),
          Stack(
            children: [
              Padding(
                padding: EdgeInsets.only(
                  left: mine ? 0 : 11,
                  right: mine ? 11 : 0,
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: quoteColor.withAlpha(100),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  padding: const EdgeInsets.fromLTRB(15, 10, 15, 10),
                  child: _QuotedText(text: targetText),
                ),
              ),
              Positioned(
                top: 0,
                bottom: 0,
                width: 3,
                left: mine ? null : 0,
                right: mine ? 0 : null,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.onSurfaceVariant.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReactionPickerOverlay extends StatelessWidget {
  const _ReactionPickerOverlay({
    required this.link,
    required this.mine,
    required this.placeBelow,
    required this.colors,
    required this.options,
    required this.onSelect,
    required this.onDismiss,
  });

  final LayerLink link;
  final bool mine;
  final bool placeBelow;
  final ColorScheme colors;
  final List<String> options;
  final ValueChanged<String> onSelect;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    const gap = 8.0;

    final targetAnchor = placeBelow
        ? (mine ? Alignment.bottomRight : Alignment.bottomLeft)
        : (mine ? Alignment.topRight : Alignment.topLeft);

    final followerAnchor = placeBelow
        ? (mine ? Alignment.topRight : Alignment.topLeft)
        : (mine ? Alignment.bottomRight : Alignment.bottomLeft);

    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: onDismiss,
            onPanStart: (_) => onDismiss(),
          ),
        ),
        CompositedTransformFollower(
          link: link,
          showWhenUnlinked: false,
          targetAnchor: targetAnchor,
          followerAnchor: followerAnchor,
          offset: Offset(0, placeBelow ? gap : -gap),
          child: Material(
            color: colors.surfaceContainerHighest,
            elevation: 6,
            borderRadius: BorderRadius.circular(28),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final emoji in options)
                    IconButton(
                      tooltip: 'React with $emoji',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => onSelect(emoji),
                      icon: Text(emoji, style: const TextStyle(fontSize: 16)),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SwipeReplyIndicator extends StatelessWidget {
  const _SwipeReplyIndicator({
    required this.mine,
    required this.width,
    required this.progress,
    required this.sentAt,
  });

  final bool mine;
  final double width;
  final double progress;
  final DateTime sentAt;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Positioned(
      top: 0,
      bottom: 0,
      width: width,
      right: mine ? -width : null,
      left: mine ? null : -width,
      child: IgnorePointer(
        child: Opacity(
          opacity: progress,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.reply_rounded, color: colors.primary, size: 22),
                Text(
                  TimeOfDay.fromDateTime(sentAt.toLocal()).format(context),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows up to [maxLines] lines and ends with "… more" when the text is longer.
class _QuotedText extends StatelessWidget {
  const _QuotedText({required this.text, this.maxLines = 3});

  final String text;
  final int maxLines;

  static const _more = '… more';

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style;
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: text, style: style),
          textDirection: direction,
          textScaler: scaler,
          maxLines: maxLines,
        )..layout(maxWidth: constraints.maxWidth);

        if (!painter.didExceedMaxLines) {
          return Text(text, style: style);
        }

        final more = TextPainter(
          text: TextSpan(text: _more, style: style),
          textDirection: direction,
          textScaler: scaler,
        )..layout();

        final lastLine = painter.computeLineMetrics().last;
        final y = lastLine.baseline - lastLine.ascent + lastLine.height / 2;
        final x = (constraints.maxWidth - more.width)
            .clamp(0.0, constraints.maxWidth)
            .toDouble();
        final cut = painter.getPositionForOffset(Offset(x, y)).offset;
        final visible = text.substring(0, cut).trimRight();

        return Text.rich(
          TextSpan(
            text: visible,
            style: style,
            children: const [TextSpan(text: _more)],
          ),
          maxLines: maxLines,
          overflow: TextOverflow.clip,
        );
      },
    );
  }
}
