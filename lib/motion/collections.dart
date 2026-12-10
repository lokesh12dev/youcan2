import 'package:flutter/material.dart';

import 'motion.dart';

/// A stacked rank list.
///
/// Cards overlap like a fanned deck; when the order changes each card springs
/// to its new rank while the rank badge cross-fades, so a promotion is visible
/// rather than a silent re-sort (change blindness).
class StackRank extends StatelessWidget {
  const StackRank({
    super.key,
    required this.items,
    this.itemHeight = 72,
    this.overlap = 18,
    this.duration = MotionTokens.slow,
  });

  final List<Widget> items;
  final double itemHeight;
  final double overlap;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final step = itemHeight - overlap;
    final height = items.isEmpty ? 0.0 : itemHeight + step * (items.length - 1);
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return SizedBox(
      height: height,
      child: Stack(
        children: [
          for (var i = 0; i < items.length; i++)
            AnimatedPositioned(
              key: ValueKey(items[i].key ?? i),
              duration: MotionTokens.scaled(duration, reduce: reduce),
              curve: Curves.easeOutBack,
              top: i * step,
              left: 0,
              right: 0,
              height: itemHeight,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.18),
                            blurRadius: 10 + i * 2.0,
                            offset: Offset(0, 4 + i * 1.5),
                          ),
                        ],
                      ),
                      child: items[i],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// A rank badge that rolls to the new number instead of swapping.
class RankBadge extends StatelessWidget {
  const RankBadge({super.key, required this.rank, this.color});

  final int rank;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final gc = Theme.of(context);
    final c = color ?? gc.colorScheme.primary;
    return AnimatedSwitcher(
      duration: MotionTokens.base,
      switchInCurve: Curves.easeOutBack,
      transitionBuilder: (child, a) => ScaleTransition(
        scale: a,
        child: FadeTransition(opacity: a, child: child),
      ),
      child: Container(
        key: ValueKey(rank),
        width: 28,
        height: 28,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: c.withValues(alpha: 0.16), shape: BoxShape.circle),
        child: Text('$rank', style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: 13)),
      ),
    );
  }
}

/// A reorderable list with a "pick up and roll" affordance: the picked row
/// lifts, scales and casts a shadow while its siblings roll out of the way.
class PickAndRollList extends StatelessWidget {
  const PickAndRollList({
    super.key,
    required this.children,
    required this.onReorder,
    this.padding = EdgeInsets.zero,
  });

  final List<Widget> children;
  final void Function(int oldIndex, int newIndex) onReorder;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final gc = Theme.of(context);
    return ReorderableListView(
      padding: padding,
      buildDefaultDragHandles: true,
      onReorderItem: onReorder,
      proxyDecorator: (child, index, animation) {
        return AnimatedBuilder(
          animation: animation,
          builder: (context, child) {
            final t = Curves.easeOutBack.transform(animation.value.clamp(0.0, 1.0));
            return Transform.scale(
              scale: 1 + 0.05 * t,
              child: Material(
                color: Colors.transparent,
                elevation: 12 * t,
                shadowColor: gc.colorScheme.primary.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(18),
                child: child,
              ),
            );
          },
          child: child,
        );
      },
      children: children,
    );
  }
}
