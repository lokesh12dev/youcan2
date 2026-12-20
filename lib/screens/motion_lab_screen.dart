import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../motion/motion_library.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// An in-app playground for the motion layer, reachable from Settings.
///
/// Every effect the owner requested has a live demo here, so the behavior can
/// be judged in the real app rather than from a description.
class MotionLabScreen extends StatefulWidget {
  const MotionLabScreen({super.key, this.embedded = false});

  /// When embedded in Settings the lab renders without its own scaffold.
  final bool embedded;

  @override
  State<MotionLabScreen> createState() => _MotionLabScreenState();
}

class _MotionLabScreenState extends State<MotionLabScreen> {
  int _number = 128;
  int _fitts = 0;
  int _changes = 0;
  bool _morphed = false;
  bool _lever = true;
  double _springTarget = 0;
  Future<int>? _slowTask;
  Future<int>? _fastTask;
  int _rankOffset = 0;
  final _rankKeys = [ValueKey('a'), ValueKey('b'), ValueKey('c'), ValueKey('d')];

  final _pickItems = <String>['Warm-up', 'Squat', 'Bench', 'Row', 'Core'];
  final _flingItems = <int>[1, 2, 3];

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final body = ListView(
      padding: widget.embedded ? const EdgeInsets.fromLTRB(0, 0, 0, 24) : const EdgeInsets.fromLTRB(20, 8, 20, 60),
      physics: const RubberBandScrollPhysics(),
      shrinkWrap: widget.embedded,
      children: [
          _section(
            gc,
            'Rolling numbers',
            'Digits roll like an odometer and the value anticipates its direction.',
            Row(children: [
              FittsTarget(
                onTap: () => setState(() => _number -= 7),
                child: Icon(Icons.remove_circle_outline, color: gc.textSecondary),
              ),
              const SizedBox(width: 16),
              RollingCounter(
                value: _number,
                style: AppTheme.f(34, weight: FontWeight.w800, color: gc.text),
              ),
              const SizedBox(width: 16),
              FittsTarget(
                onTap: () => setState(() => _number += 7),
                child: Icon(Icons.add_circle_outline, color: gc.accent),
              ),
            ]),
          ),
          _section(
            gc,
            'Stack ranks',
            'Overlapping cards spring to their new rank; the badge rolls.',
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              StackRank(
                items: [
                  for (var i = 0; i < 4; i++)
                    Material(
                      key: _rankKeys[(_rankOffset + i) % 4],
                      color: Color.lerp(gc.bgRaised, gc.accent, 0.08 * i + 0.04),
                      borderRadius: BorderRadius.circular(20),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(children: [
                          RankBadge(rank: (_rankOffset + i) % 4 + 1),
                          const SizedBox(width: 12),
                          Text('Player ${(_rankOffset + i) % 4 + 1}',
                              style: AppTheme.f(15, weight: FontWeight.w700, color: gc.text)),
                        ]),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: _button(gc, 'Shuffle ranks', () => setState(() => _rankOffset++)),
              ),
            ]),
          ),
          _section(
            gc,
            'Squash, stretch & exaggeration',
            'Volume is preserved on press; release overshoots with elastic exaggeration.',
            Center(
              child: SquashPressable(
                onTap: () => setState(() => _number += 1),
                child: Container(
                  width: 200,
                  padding: const EdgeInsets.symmetric(vertical: 26),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: gc.accent,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Text(t.motionPressMe,
                      style: AppTheme.f(18, weight: FontWeight.w800, color: gc.onEmber)),
                ),
              ),
            ),
          ),
          _section(
            gc,
            'Anticipation',
            'The icon winds up backwards before it moves forward.',
            Center(
              child: Anticipate(
                trigger: _number,
                builder: (context, t) => Transform.translate(
                  offset: Offset(0, -14 * t),
                  child: Transform.rotate(
                    angle: t * 0.6,
                    child: Icon(Icons.rocket_launch_outlined, size: 40, color: gc.accent),
                  ),
                ),
              ),
            ),
          ),
          _section(
            gc,
            'Interruptible motion',
            'Tap quickly: the spring retargets mid-flight from its current value and velocity.',
            Column(children: [
              SpringMotion(
                target: _springTarget,
                builder: (context, v) => Align(
                  alignment: Alignment(-1 + 2 * v.clamp(0.0, 1.0), 0),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(color: gc.accent, shape: BoxShape.circle),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              _button(gc, 'Retarget', () => setState(() => _springTarget = _springTarget == 0 ? 1 : 0)),
            ]),
          ),
          _section(
            gc,
            'Shared element & origin awareness',
            'The card flies from where you tapped: the route grows out of the source rect.',
            Align(
              alignment: Alignment.centerLeft,
              child: Builder(
                builder: (context) => GestureDetector(
                  onTap: () {
                    final origin = originRectOf(context);
                    Navigator.of(context).push(OriginRoute(
                      origin: origin,
                      builder: (_) => _SharedPage(tag: 'shared-card'),
                    ));
                  },
                  child: SharedOrigin(
                    tag: 'shared-card',
                    child: Container(
                      width: 140,
                      height: 80,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [gc.accent, gc.accentSoft]),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Text(t.motionOpen, style: AppTheme.f(15, weight: FontWeight.w800, color: gc.onEmber)),
                    ),
                  ),
                ),
              ),
            ),
          ),
          _section(
            gc,
            'Morph',
            'Size, radius and color morph while the content cross-fades.',
            GestureDetector(
              onTap: () => setState(() => _morphed = !_morphed),
              child: MorphCard(
                morphed: _morphed,
                collapsed: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.expand_more, color: gc.textSecondary),
                  const SizedBox(width: 6),
                  Text(t.motionExpand, style: AppTheme.f(14, weight: FontWeight.w700, color: gc.textSecondary)),
                ]),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.auto_awesome, color: gc.onEmber),
                    const SizedBox(height: 8),
                    Text(t.motionMorphedCard, style: AppTheme.f(16, weight: FontWeight.w800, color: gc.onEmber)),
                  ]),
                ),
              ),
            ),
          ),
          _section(
            gc,
            'Scroll snap & rubber banding',
            'Fling the rail: it snaps to a card boundary and resists at the edges.',
            SnapRail(
              height: 110,
              itemExtent: 150,
              children: [
                for (var i = 0; i < 6; i++)
                  Container(
                    decoration: BoxDecoration(
                      color: gc.bgRaised,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: gc.border),
                    ),
                    alignment: Alignment.center,
                    child: Text('Card ${i + 1}', style: AppTheme.f(14, weight: FontWeight.w700, color: gc.text)),
                  ),
              ],
            ),
          ),
          _section(
            gc,
            'Lever illusion',
            'Drag or tap: the knob rotates like a lever and resists past its track.',
            Center(child: LeverSwitch(value: _lever, onChanged: (v) => setState(() => _lever = v))),
          ),
          _section(
            gc,
            'Doherty threshold & skeleton screens',
            'Fast work (100 ms) shows nothing; slow work (900 ms) shows a skeleton after 400 ms.',
            Column(children: [
              Row(children: [
                _button(gc, 'Fast task', () => setState(() => _fastTask = Future.delayed(const Duration(milliseconds: 100), () => 1))),
                const SizedBox(width: 10),
                _button(gc, 'Slow task', () => setState(() => _slowTask = Future.delayed(const Duration(milliseconds: 900), () => 2))),
              ]),
              const SizedBox(height: 12),
              if (_fastTask != null)
                DohertyBuilder<int>(
                  future: _fastTask!,
                  skeleton: const SkeletonList(rows: 2),
                  builder: (_, v) => Text('Fast result: $v', style: AppTheme.f(14, color: gc.text)),
                ),
              if (_slowTask != null)
                DohertyBuilder<int>(
                  future: _slowTask!,
                  skeleton: const SkeletonList(rows: 2),
                  builder: (_, v) => Text('Slow result: $v', style: AppTheme.f(14, color: gc.text)),
                ),
            ]),
          ),
          _section(
            gc,
            'Fitts\' law',
            'The visual dot is tiny, but the hit area is at least 48×48.',
            Row(children: [
              FittsTarget(
                onTap: () => setState(() => _fitts++),
                semanticLabel: 'Tiny target',
                child: Container(width: 14, height: 14, decoration: BoxDecoration(color: gc.accent, shape: BoxShape.circle)),
              ),
              const SizedBox(width: 16),
              Text('Hits: $_fitts', style: AppTheme.f(14, color: gc.textSecondary)),
            ]),
          ),
          _section(
            gc,
            'Von Restorff (isolation)',
            'The differing action is the one people remember.',
            Row(children: [
              Expanded(child: _button(gc, 'Plain', () {})),
              const SizedBox(width: 10),
              Expanded(child: VonRestorffHighlight(child: _button(gc, 'Primary', () {}, accent: true))),
              const SizedBox(width: 10),
              Expanded(child: _button(gc, 'Plain', () {})),
            ]),
          ),
          _section(
            gc,
            'Change blindness',
            'A value change flashes and nudges so it is not missed.',
            Row(children: [
              FittsTarget(
                onTap: () => setState(() => _changes++),
                child: Icon(Icons.add_circle_outline, color: gc.accent),
              ),
              const SizedBox(width: 16),
              ChangeFlash(
                value: _changes,
                child: Text('Changed $_changes times', style: AppTheme.f(15, weight: FontWeight.w700, color: gc.text)),
              ),
            ]),
          ),
          _section(
            gc,
            'Pick and roll',
            'Drag a row: it lifts while the others roll out of the way.',
            SizedBox(
              height: 260,
              child: PickAndRollList(
                onReorder: (oldIndex, newIndex) => setState(() {
                  if (newIndex > oldIndex) newIndex--;
                  final item = _pickItems.removeAt(oldIndex);
                  _pickItems.insert(newIndex, item);
                }),
                children: [
                  for (var i = 0; i < _pickItems.length; i++)
                    Padding(
                      key: ValueKey(_pickItems[i]),
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        decoration: BoxDecoration(
                          color: gc.bgRaised,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: gc.border),
                        ),
                        child: Row(children: [
                          Icon(Icons.drag_indicator, color: gc.textTertiary, size: 18),
                          const SizedBox(width: 10),
                          Text(_pickItems[i], style: AppTheme.f(14, weight: FontWeight.w600, color: gc.text)),
                        ]),
                      ),
                    ),
                ],
              ),
            ),
          ),
          _section(
            gc,
            'Fling',
            'Fling a card away; a weak drag springs it back.',
            Column(children: [
              for (final id in _flingItems)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: FlingDismissible(
                    onDismissed: () => setState(() => _flingItems.remove(id)),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                      decoration: BoxDecoration(color: gc.bgRaised2, borderRadius: BorderRadius.circular(16)),
                      child: Text('Fling card $id', style: AppTheme.f(14, weight: FontWeight.w600, color: gc.text)),
                    ),
                  ),
                ),
            ]),
          ),
        ],
    );
    if (widget.embedded) return body;
    return Scaffold(
      backgroundColor: gc.bg,
      appBar: AppBar(
        backgroundColor: gc.bg,
        title: Text(t.motionLabTitle, style: AppTheme.f(20, weight: FontWeight.w800, color: gc.text)),
      ),
      body: body,
    );
  }

  Widget _section(GymColors gc, String title, String caption, Widget child) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTheme.f(16, weight: FontWeight.w800, color: gc.text)),
          const SizedBox(height: 4),
          Text(caption, style: AppTheme.f(12, color: gc.textTertiary, height: 1.4)),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _button(GymColors gc, String label, VoidCallback onTap, {bool accent = false}) {
    return SquashPressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: accent ? gc.accent : gc.bgRaised2,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: AppTheme.f(13, weight: FontWeight.w700, color: accent ? gc.onEmber : gc.text),
        ),
      ),
    );
  }
}

class _SharedPage extends StatelessWidget {
  const _SharedPage({required this.tag});

  final String tag;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Scaffold(
      backgroundColor: gc.bg,
      appBar: AppBar(backgroundColor: gc.bg, title: Text(t.motionOrigin, style: AppTheme.f(18, weight: FontWeight.w800, color: gc.text))),
      body: Center(
        child: SharedOrigin(
          tag: tag,
          child: Container(
            width: 280,
            height: 160,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [gc.accent, gc.accentSoft]),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Text(t.motionSharedElement, style: AppTheme.f(15, weight: FontWeight.w800, color: gc.onEmber)),
          ),
        ),
      ),
    );
  }
}
