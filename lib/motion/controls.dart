import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import 'motion.dart';

/// A physical lever toggle.
///
/// Dragging past the halfway point flips it; a drag beyond the track is
/// resisted with a rubber-band formula so it feels attached to something.
/// Tapping also toggles, and the knob rotates like a lever rather than sliding
/// like a plain switch.
class LeverSwitch extends StatefulWidget {
  const LeverSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.width = 132,
    this.height = 52,
    this.track,
    this.knobColor,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final double width;
  final double height;
  final Color? track;
  final Color? knobColor;

  @override
  State<LeverSwitch> createState() => _LeverSwitchState();
}

class _LeverSwitchState extends State<LeverSwitch> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController.unbounded(
    vsync: this,
    value: widget.value ? 1 : 0,
  );
  static const _overshoot = 0.18;

  @override
  void didUpdateWidget(LeverSwitch old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value && !_c.isAnimating) _settle(widget.value);
  }

  void _settle(bool on) {
    final target = on ? 1.0 : 0.0;
    _c.animateWith(SpringSimulation(MotionTokens.spring, _c.value, target, 0));
  }

  void _drag(double dx, double travel) {
    final raw = _c.value + dx / travel;
    // Rubber-band beyond the track ends instead of hard clamping.
    if (raw < 0) {
      _c.value = -rubberBand(-raw * travel, travel) / travel;
    } else if (raw > 1) {
      _c.value = 1 + rubberBand((raw - 1) * travel, travel) / travel;
    } else {
      _c.value = raw;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gc = Theme.of(context);
    final travel = widget.width - widget.height;
    final track = widget.track ?? gc.colorScheme.surfaceContainerHighest;
    final knob = widget.knobColor ?? gc.colorScheme.primary;
    return Semantics(
      toggled: widget.value,
      button: true,
      onTap: () {
        widget.onChanged(!widget.value);
        _settle(!widget.value);
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          widget.onChanged(!widget.value);
          _settle(!widget.value);
        },
        onHorizontalDragUpdate: (d) => setState(() => _drag(d.delta.dx, travel)),
        onHorizontalDragEnd: (_) {
          final on = _c.value > 0.5;
          if (on != widget.value) widget.onChanged(on);
          setState(() => _settle(on));
        },
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _c.value.clamp(-_overshoot, 1 + _overshoot);
            return Container(
              width: widget.width,
              height: widget.height,
              decoration: BoxDecoration(
                color: Color.lerp(track, knob.withValues(alpha: 0.22), t.clamp(0.0, 1.0)),
                borderRadius: BorderRadius.circular(widget.height / 2),
                border: Border.all(color: gc.dividerColor),
              ),
              child: Stack(
                children: [
                  Positioned(
                    left: 6 + travel * t,
                    top: 6,
                    child: Transform.rotate(
                      angle: (t - 0.5) * 0.9,
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        width: widget.height - 12,
                        height: widget.height - 12,
                        decoration: BoxDecoration(
                          color: knob,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: knob.withValues(alpha: 0.35),
                              blurRadius: 10 * (1 + t.abs()),
                              offset: Offset(0, 3 + 3 * t),
                            ),
                          ],
                        ),
                        child: Icon(
                          Icons.power_settings_new,
                          size: 18,
                          color: gc.colorScheme.onPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Enforces Fitts' law: an interactive element is never smaller than
/// [minSize] and keeps its hit area when visually small.
class FittsTarget extends StatelessWidget {
  const FittsTarget({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.minSize = 48,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double minSize;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      label: semanticLabel,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onLongPress: onLongPress,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: minSize, minHeight: minSize),
          child: Center(child: child),
        ),
      ),
    );
  }
}

/// The Von Restorff (isolation) effect: the one item that differs is the one
/// people remember. [isolated] lifts, warms and slightly enlarges [child] while
/// its siblings stay plain.
class VonRestorffHighlight extends StatelessWidget {
  const VonRestorffHighlight({
    super.key,
    required this.child,
    this.isolated = true,
    this.scale = 1.05,
    this.accent,
  });

  final Widget child;
  final bool isolated;
  final double scale;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final gc = Theme.of(context);
    final color = accent ?? gc.colorScheme.primary;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: isolated ? 1 : 0),
      duration: MotionTokens.scaled(MotionTokens.base, reduce: reduce),
      curve: Curves.easeOutBack,
      builder: (context, t, child) {
        return Transform.scale(
          scale: 1 + (scale - 1) * t,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                if (t > 0)
                  BoxShadow(
                    color: color.withValues(alpha: 0.25 * t),
                    blurRadius: 22 * t,
                    offset: Offset(0, 8 * t),
                  ),
              ],
            ),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

/// Makes a value change impossible to miss (mitigates change blindness):
/// the changed content flashes its accent and nudges in the direction of the
/// change instead of silently swapping.
class ChangeFlash extends StatefulWidget {
  const ChangeFlash({
    super.key,
    required this.value,
    required this.child,
    this.color,
    this.duration = MotionTokens.slow,
  });

  final Object? value;
  final Widget child;
  final Color? color;
  final Duration duration;

  @override
  State<ChangeFlash> createState() => _ChangeFlashState();
}

class _ChangeFlashState extends State<ChangeFlash> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration, value: 1);

  @override
  void didUpdateWidget(ChangeFlash old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? Theme.of(context).colorScheme.primary;
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final t = Curves.easeOut.transform(_c.value);
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: Color.lerp(color.withValues(alpha: 0.22), Colors.transparent, t),
          ),
          child: Transform.translate(
            offset: Offset(0, -3 * (1 - t)),
            child: child,
          ),
        );
      },
    );
  }
}
