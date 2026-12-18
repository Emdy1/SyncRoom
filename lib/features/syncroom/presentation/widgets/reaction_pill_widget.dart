import 'package:flutter/material.dart';

/// Plain data for the pill, so this file doesn't depend on your reaction model.
typedef ReactionPillItem = ({String emoji, int count, bool reactedByMe});

class ReactionPill extends StatelessWidget {
  const ReactionPill({
    super.key,
    required this.reactions,
    required this.onTap,
    this.ringColor,
  });

  final List<ReactionPillItem> reactions;

  /// Called with the emoji that was tapped.
  final ValueChanged<String> onTap;

  /// Chat background color. Gives the Instagram "cut-out" ring around the pill.
  final Color? ringColor;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    // most used first
    final sorted = [...reactions]..sort((a, b) => b.count.compareTo(a.count));
    final total = sorted.fold<int>(0, (sum, r) => sum + r.count);
    final selected = sorted.any((r) => r.reactedByMe);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(18),
        border: ringColor == null
            ? null
            : Border.all(color: ringColor!, width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final r in sorted)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onTap(r.emoji),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1.5),
                child: Transform.translate(
                  offset: const Offset(0.3, -1),
                  child: Text(r.emoji, style: const TextStyle(fontSize: 14)),
                ),
              ),
            ),
          if (total > 1) ...[
            const SizedBox(width: 3),
            Transform.translate(
              offset: const Offset(0, -0.7),
              child: Text(
                '$total',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: selected ? colors.onPrimaryContainer : null,
                ),
              ),
            ),
            const SizedBox(width: 2),
          ],
        ],
      ),
    );
  }
}
