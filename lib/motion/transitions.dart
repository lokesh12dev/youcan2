import 'package:flutter/material.dart';

import 'motion.dart';

/// Captures the global rect of the widget behind [context], if laid out.
///
/// Used to make a route transition *originate* from what the user tapped
/// instead of from the screen edge.
Rect? originRectOf(BuildContext context) {
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.hasSize) return null;
  return box.localToGlobal(Offset.zero) & box.size;
}

/// A route whose entrance grows from the tapped element's [origin] rect.
///
/// The origin is converted into an [Alignment] so the scale transform is
/// anchored over the source widget: the new page appears to open *out of* it.
class OriginRoute<T> extends PageRouteBuilder<T> {
  OriginRoute({required this.origin, required WidgetBuilder builder, super.settings})
      : super(
          transitionDuration: MotionTokens.slow,
          reverseTransitionDuration: MotionTokens.base,
          pageBuilder: (context, animation, secondary) => builder(context),
          transitionsBuilder: (context, animation, secondary, child) {
            final curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
              reverseCurve: Curves.easeInCubic,
            );
            return _OriginScale(origin: origin, animation: curved, child: child);
          },
        );

  final Rect? origin;
}

class _OriginScale extends StatelessWidget {
  const _OriginScale({required this.origin, required this.animation, required this.child});

  final Rect? origin;
  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final rect = origin;
    final alignment = rect == null || size.isEmpty
        ? Alignment.center
        : Alignment(
            (rect.center.dx / size.width) * 2 - 1,
            (rect.center.dy / size.height) * 2 - 1,
          );
    // Start close to the source element's relative size so the growth is
    // proportional to what was tapped.
    final start = rect == null || size.isEmpty
        ? 0.92
        : (rect.width / size.width).clamp(0.25, 0.92);
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final t = animation.value;
        final scale = start + (1 - start) * t;
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.scale(scale: scale, alignment: alignment, child: child),
        );
      },
    );
  }
}

/// A shared-element wrapper: the same [tag] on two routes makes Flutter fly the
/// element between them while the rest of the page transitions around it.
class SharedOrigin extends StatelessWidget {
  const SharedOrigin({super.key, required this.tag, required this.child});

  final Object tag;
  final Widget child;

  @override
  Widget build(BuildContext context) => Hero(tag: tag, child: child);
}

/// A container that morphs its size, radius and color between two states
/// while its content cross-fades.
class MorphCard extends StatelessWidget {
  const MorphCard({
    super.key,
    required this.morphed,
    required this.child,
    required this.collapsed,
    this.collapsedSize = const Size(160, 56),
    this.morphedSize = const Size(320, 160),
    this.radius = 28,
    this.duration = MotionTokens.slow,
  });

  final bool morphed;
  final Widget child;
  final Widget collapsed;
  final Size collapsedSize;
  final Size morphedSize;
  final double radius;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final gc = Theme.of(context);
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final size = morphed ? morphedSize : collapsedSize;
    return AnimatedContainer(
      duration: MotionTokens.scaled(duration, reduce: reduce),
      curve: Curves.easeInOutCubicEmphasized,
      width: size.width,
      height: size.height,
      decoration: BoxDecoration(
        color: morphed ? gc.colorScheme.primary : gc.colorScheme.surface,
        borderRadius: BorderRadius.circular(morphed ? radius * 0.6 : radius),
        border: Border.all(color: gc.dividerColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: AnimatedSwitcher(
        duration: MotionTokens.scaled(MotionTokens.base, reduce: reduce),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        child: morphed ? KeyedSubtree(key: const ValueKey('morphed'), child: child) : KeyedSubtree(key: const ValueKey('collapsed'), child: collapsed),
      ),
    );
  }
}
