import 'package:flutter/animation.dart';

/// Motion tokens shared by the YouCan motion layer.
///
/// The values encode the interaction principles the owner asked for:
/// * [doherty]: feedback must begin within ~400 ms of an action.
/// * [quick]/[base]/[slow]: a small, consistent duration scale.
/// * [spring]/[gentle]: interruptible, physical settling instead of fixed curves.
abstract final class MotionTokens {
  /// Doherty threshold: acknowledge an action before this elapses.
  static const Duration doherty = Duration(milliseconds: 400);
  static const Duration quick = Duration(milliseconds: 120);
  static const Duration base = Duration(milliseconds: 240);
  static const Duration slow = Duration(milliseconds: 420);
  static const Duration slam = Duration(milliseconds: 620);

  /// Snappy spring for presses and small controls.
  static const SpringDescription spring = SpringDescription(mass: 1, stiffness: 500, damping: 30);

  /// Softer spring for layout and card movement.
  static const SpringDescription gentle = SpringDescription(mass: 1, stiffness: 260, damping: 22);

  /// Responsive-capable durations: zero when the platform disables animations.
  static Duration scaled(Duration d, {required bool reduce}) => reduce ? Duration.zero : d;
}

/// An anticipation curve: winds up slightly opposite to the target before
/// travelling forward with an overshoot, then settles exactly at 1.
class AnticipateCurve extends Curve {
  const AnticipateCurve({this.windUp = 0.12, this.overshoot = 1.1});

  final double windUp;
  final double overshoot;

  @override
  double transformInternal(double t) {
    if (t < 0.22) return -windUp * (t / 0.22);
    final u = (t - 0.22) / 0.78;
    // easeOutBack with a configurable overshoot amplitude
    final s = 1.70158 * (overshoot - 1) * 4;
    final v = u - 1;
    return 1 + (s + 1) * v * v * v + s * v * v;
  }
}

/// Rubber-band resistance for a drag [offset] past a [bound].
///
/// Uses the iOS-style asymptotic formula: the further you pull, the less you
/// get, and you can never exceed [bound] + [dimension].
double rubberBand(double offset, double dimension, {double coefficient = 0.55}) {
  if (offset <= 0 || dimension <= 0) return offset;
  return (1 - (1 / (offset * coefficient / dimension + 1))) * dimension;
}
