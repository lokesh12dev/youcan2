import 'package:flutter/material.dart';

import '../widgets/rolling_text.dart';
import 'motion.dart';

/// A numeric display that rolls to its new value.
///
/// On change it first dips slightly in the opposite direction (anticipation)
/// then rolls up/down through intermediate values, ending on [value]. The
/// digits themselves animate with [RollingText], which moves each character
/// like an odometer instead of swapping the string.
class RollingCounter extends StatefulWidget {
  const RollingCounter({
    super.key,
    required this.value,
    required this.style,
    this.format,
    this.duration = MotionTokens.slam,
    this.anticipate = true,
    this.textAlign = TextAlign.left,
  });

  final num value;
  final TextStyle style;
  final String Function(num value)? format;
  final Duration duration;
  final bool anticipate;
  final TextAlign textAlign;

  @override
  State<RollingCounter> createState() => _RollingCounterState();
}

class _RollingCounterState extends State<RollingCounter> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration);
  late num _from = widget.value;
  late num _to = widget.value;

  @override
  void didUpdateWidget(RollingCounter old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) {
      _from = old.value;
      _to = widget.value;
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  String _label(num v) => (widget.format ?? (n) => n.toString())(v);

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) return RollingText(_label(widget.value), style: widget.style, textAlign: widget.textAlign);
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.isAnimating
            ? (widget.anticipate ? const AnticipateCurve(windUp: 0.03).transform(_c.value) : Curves.easeOutCubic.transform(_c.value))
            : 1.0;
        final v = _from + (_to - _from) * t;
        return RollingText(_label(v), style: widget.style, textAlign: widget.textAlign);
      },
    );
  }
}
