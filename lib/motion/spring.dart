import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import 'motion.dart';

/// Interruptible spring motion.
///
/// A retarget mid-flight continues from the current value and velocity instead
/// of jumping to a new tween, so a gesture or state change can reverse an
/// animation at any instant without a visual discontinuity.
class SpringMotion extends StatefulWidget {
  const SpringMotion({
    super.key,
    required this.target,
    required this.builder,
    this.spring = MotionTokens.spring,
    this.from = 0,
    this.onSettled,
  });

  final double target;
  final Widget Function(BuildContext context, double value) builder;
  final SpringDescription spring;
  final double from;
  final VoidCallback? onSettled;

  @override
  State<SpringMotion> createState() => _SpringMotionState();
}

class _SpringMotionState extends State<SpringMotion> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController.unbounded(vsync: this)
    ..addListener(_tick);
  double _lastValue = 0;
  Duration _lastAt = Duration.zero;
  double _velocity = 0;

  @override
  void initState() {
    super.initState();
    _lastValue = widget.from;
    _controller.value = widget.from;
    _retarget(widget.target);
  }

  @override
  void didUpdateWidget(SpringMotion old) {
    super.didUpdateWidget(old);
    if (old.target != widget.target) _retarget(widget.target);
  }

  void _tick() {
    final now = _controller.lastElapsedDuration ?? Duration.zero;
    final dt = (now - _lastAt).inMicroseconds / 1e6;
    if (dt > 0) _velocity = (_controller.value - _lastValue) / dt;
    _lastValue = _controller.value;
    _lastAt = now;
    if (mounted) setState(() {});
  }

  void _retarget(double target) {
    final simulation = SpringSimulation(widget.spring, _controller.value, target, _velocity);
    _controller.animateWith(simulation).whenCompleteOrCancel(() {
      if (mounted && (_controller.value - target).abs() < 0.001) widget.onSettled?.call();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _controller.value);
}
