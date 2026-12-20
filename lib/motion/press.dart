import 'package:flutter/material.dart';

import 'motion.dart';

/// A pressable that squashes on contact and stretches back with overshoot.
///
/// Volume is roughly preserved (scaleY shrinks while scaleX grows), which reads
/// as a physical press rather than a plain size change. The release uses an
/// overshoot curve so the control springs past its resting size (exaggeration)
/// instead of easing flatly.
class SquashPressable extends StatefulWidget {
  const SquashPressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.squash = 0.06,
    this.enabled = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double squash;
  final bool enabled;

  @override
  State<SquashPressable> createState() => _SquashPressableState();
}

class _SquashPressableState extends State<SquashPressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final s = widget.enabled ? widget.squash : 0.0;
    return Listener(
      onPointerDown: widget.enabled ? (_) => _set(true) : null,
      onPointerUp: widget.enabled ? (_) => _set(false) : null,
      onPointerCancel: widget.enabled ? (_) => _set(false) : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.enabled ? widget.onTap : null,
        onLongPress: widget.enabled ? widget.onLongPress : null,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 1, end: _down ? 1 - s : 1),
          duration: MotionTokens.scaled(_down ? MotionTokens.quick : MotionTokens.slow, reduce: reduce),
          curve: _down ? Curves.easeOutCubic : Curves.elasticOut,
          builder: (context, scale, child) {
            final squeeze = 1 - scale;
            return Transform.scale(
              scaleX: 1 + squeeze * 0.55,
              scaleY: scale,
              alignment: Alignment.center,
              child: child,
            );
          },
          child: widget.child,
        ),
      ),
    );
  }
}

/// Drives a one-shot change animation with an anticipation wind-up.
///
/// When [trigger] changes the animation first moves slightly *backwards*
/// (anticipation), then forwards past the target and settles.
class Anticipate extends StatefulWidget {
  const Anticipate({
    super.key,
    required this.trigger,
    required this.builder,
    this.duration = MotionTokens.slow,
    this.windUp = 0.12,
  });

  final Object? trigger;
  final Widget Function(BuildContext context, double value) builder;
  final Duration duration;
  final double windUp;

  @override
  State<Anticipate> createState() => _AnticipateState();
}

class _AnticipateState extends State<Anticipate> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration, value: 1);
  late final CurveAnimation _curve = CurveAnimation(_c, AnticipateCurve(windUp: widget.windUp));

  @override
  void didUpdateWidget(Anticipate old) {
    super.didUpdateWidget(old);
    if (old.trigger != widget.trigger) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _curve,
        builder: (context, _) => widget.builder(context, _curve.value),
      );
}

/// A tiny [Animation<double>] view of a controller through a [Curve].
class CurveAnimation extends Animation<double> with AnimationWithParentMixin<double> {
  CurveAnimation(this.parent, this.curve);

  @override
  final Animation<double> parent;
  final Curve curve;

  @override
  double get value => curve.transform(parent.value.clamp(0.0, 1.0));
}
