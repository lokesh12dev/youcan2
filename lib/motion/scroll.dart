import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import 'motion.dart';

/// Scroll physics that always settles on a multiple of [itemExtent].
///
/// Works on top of the parent physics, so overscroll keeps its rubber-band
/// behavior while in-range movement snaps to the nearest item.
class SnapScrollPhysics extends ScrollPhysics {
  const SnapScrollPhysics({required this.itemExtent, super.parent});

  final double itemExtent;

  @override
  SnapScrollPhysics applyTo(ScrollPhysics? ancestor) =>
      SnapScrollPhysics(itemExtent: itemExtent, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double velocity) {
    if (position.outOfRange) return super.createBallisticSimulation(position, velocity);
    final projected = position.pixels + velocity * 0.12;
    final snapped = (projected / itemExtent).roundToDouble() * itemExtent;
    final clamped = snapped.clamp(position.minScrollExtent, position.maxScrollExtent);
    if ((position.pixels - clamped).abs() < toleranceFor(position).distance && velocity.abs() < toleranceFor(position).velocity) {
      return null;
    }
    return SpringSimulation(MotionTokens.gentle, position.pixels, clamped, velocity);
  }
}

/// Rubber-band overscroll on every platform.
class RubberBandScrollPhysics extends BouncingScrollPhysics {
  const RubberBandScrollPhysics({super.parent});

  @override
  RubberBandScrollPhysics applyTo(ScrollPhysics? ancestor) =>
      RubberBandScrollPhysics(parent: buildParent(ancestor));
}

/// A snapping horizontal rail with rubber-band overscroll.
///
/// Each child is [itemExtent] wide; after a fling the rail settles on an item
/// boundary instead of stopping mid-card.
class SnapRail extends StatelessWidget {
  const SnapRail({
    super.key,
    required this.children,
    this.itemExtent = 168,
    this.height,
    this.padding = EdgeInsets.zero,
  });

  final List<Widget> children;
  final double itemExtent;
  final double? height;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height ?? itemExtent,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: padding,
        physics: SnapScrollPhysics(itemExtent: itemExtent).applyTo(const RubberBandScrollPhysics()),
        itemCount: children.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, i) => SizedBox(width: itemExtent, child: children[i]),
      ),
    );
  }
}

/// A card that can be flung away and springs back if the fling was too weak.
///
/// The offset follows the finger; on release the velocity decides between
/// dismissal (fast fling) and a spring back to rest.
class FlingDismissible extends StatefulWidget {
  const FlingDismissible({
    super.key,
    required this.child,
    this.onDismissed,
    this.threshold = 140,
    this.flingVelocity = 700,
  });

  final Widget child;
  final VoidCallback? onDismissed;
  final double threshold;
  final double flingVelocity;

  @override
  State<FlingDismissible> createState() => _FlingDismissibleState();
}

class _FlingDismissibleState extends State<FlingDismissible> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController.unbounded(vsync: this);
  double _dx = 0;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _update(DragUpdateDetails d) => setState(() => _dx += d.delta.dx);

  void _end(DragEndDetails d) {
    final velocity = d.velocity.pixelsPerSecond.dx;
    final width = context.size?.width ?? 320;
    final shouldDismiss = _dx.abs() > widget.threshold || velocity.abs() > widget.flingVelocity;
    final target = shouldDismiss ? (_dx.sign == 0 ? 1 : _dx.sign) * width * 1.4 : 0.0;
    _c.value = _dx;
    _c
        .animateWith(SpringSimulation(
          shouldDismiss ? MotionTokens.spring : MotionTokens.gentle,
          _dx,
          target,
          velocity,
        ))
        .whenComplete(() {
      if (!mounted) return;
      if (shouldDismiss) widget.onDismissed?.call();
      setState(() => _dx = 0);
    });
  }

  @override
  Widget build(BuildContext context) {
    final offset = _c.isAnimating ? _c.value : _dx;
    return GestureDetector(
      onHorizontalDragUpdate: _update,
      onHorizontalDragEnd: _end,
      child: Transform.translate(
        offset: Offset(offset, 0),
        child: Transform.rotate(angle: offset / 2400, child: widget.child),
      ),
    );
  }
}
