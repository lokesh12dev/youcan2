import 'dart:async';

import 'package:flutter/material.dart';

import '../widgets/shimmer.dart';
import 'motion.dart';

/// Doherty-threshold aware loading: if [future] finishes quickly nothing
/// flickers; only after [threshold] does a skeleton appear, and the result
/// cross-fades in. Feedback always begins within the threshold.
class DohertyBuilder<T> extends StatefulWidget {
  const DohertyBuilder({
    super.key,
    required this.future,
    required this.builder,
    required this.skeleton,
    this.threshold = MotionTokens.doherty,
  });

  final Future<T> future;
  final Widget Function(BuildContext context, T value) builder;
  final Widget skeleton;
  final Duration threshold;

  @override
  State<DohertyBuilder<T>> createState() => _DohertyBuilderState<T>();
}

class _DohertyBuilderState<T> extends State<DohertyBuilder<T>> {
  T? _value;
  bool _hasValue = false;
  bool _showSkeleton = false;
  Timer? _timer;
  Object? _token;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(DohertyBuilder<T> old) {
    super.didUpdateWidget(old);
    if (old.future != widget.future) _start();
  }

  void _start() {
    _timer?.cancel();
    final token = Object();
    _token = token;
    _hasValue = false;
    _showSkeleton = false;
    _timer = Timer(widget.threshold, () {
      if (mounted && _token == token && !_hasValue) setState(() => _showSkeleton = true);
    });
    widget.future.then((value) {
      if (!mounted || _token != token) return;
      _timer?.cancel();
      setState(() {
        _value = value;
        _hasValue = true;
        _showSkeleton = false;
      });
    }, onError: (Object _) {
      if (!mounted || _token != token) return;
      _timer?.cancel();
      setState(() => _showSkeleton = false);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final child = _hasValue
        ? widget.builder(context, _value as T)
        : _showSkeleton
            ? widget.skeleton
            : const SizedBox.shrink();
    return AnimatedSwitcher(
      duration: MotionTokens.scaled(MotionTokens.base, reduce: reduce),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: KeyedSubtree(
        key: ValueKey(_hasValue ? 'value' : (_showSkeleton ? 'skeleton' : 'idle')),
        child: child,
      ),
    );
  }
}

/// A shimmering placeholder block (a skeleton building block).
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({super.key, this.width, this.height = 16, this.radius = 10});

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.all(Radius.circular(radius)),
        child: const Shimmer(radius: 0),
      ),
    );
  }
}

/// A skeleton screen: header, list rows and a chart block, shimmering while
/// real content loads. Prefer this over a bare spinner for content areas.
class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.rows = 4, this.padding = const EdgeInsets.all(16)});

  final int rows;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SkeletonBox(width: 140, height: 22, radius: 8),
          const SizedBox(height: 16),
          for (var i = 0; i < rows; i++) ...[
            Row(
              children: [
                const SkeletonBox(width: 44, height: 44, radius: 12),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(width: i.isEven ? 180 : 140, height: 14),
                      const SizedBox(height: 8),
                      SkeletonBox(width: i.isEven ? 110 : 150, height: 12),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
          ],
          const SkeletonBox(height: 120, radius: 16),
        ],
      ),
    );
  }
}
