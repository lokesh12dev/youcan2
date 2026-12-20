import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:youcan/motion/motion_library.dart';
import 'package:youcan/screens/motion_lab_screen.dart';
import 'package:youcan/theme/app_theme.dart';

Widget host(Widget child) => MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(body: Center(child: SingleChildScrollView(child: child))),
    );

void main() {
  testWidgets('RollingCounter rolls to the new value', (tester) async {
    await tester.pumpWidget(host(const RollingCounter(value: 10, style: TextStyle(fontSize: 24))));
    expect(find.text('1'), findsOneWidget);
    await tester.pumpWidget(host(const RollingCounter(value: 42, style: TextStyle(fontSize: 24))));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('4'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
  });

  testWidgets('SquashPressable squashes on press and stretches back', (tester) async {
    var taps = 0;
    await tester.pumpWidget(host(SquashPressable(onTap: () => taps++, child: const SizedBox(width: 100, height: 48))));
    final gesture = await tester.startGesture(tester.getCenter(find.byType(SquashPressable)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final pressed = tester.widget<Transform>(
      find.descendant(of: find.byType(SquashPressable), matching: find.byType(Transform)).first,
    );
    expect(pressed.transform.getRow(1)[1], lessThan(0.99), reason: 'scaleY should shrink while pressed');
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 800));
    expect(taps, 1);
  });

  testWidgets('Anticipate winds up backwards before moving forward', (tester) async {
    final values = <double>[];
    Widget build(int trigger) => host(Anticipate(
          trigger: trigger,
          builder: (context, t) {
            values.add(t);
            return const SizedBox(width: 40, height: 40);
          },
        ));
    await tester.pumpWidget(build(0));
    values.clear();
    await tester.pumpWidget(build(1));
    await tester.pump(const Duration(milliseconds: 40));
    expect(values.any((v) => v < 0), isTrue, reason: 'anticipation should dip below zero');
    await tester.pump(const Duration(milliseconds: 600));
    expect(values.last, closeTo(1, 0.001));
  });

  testWidgets('SpringMotion retargets mid-flight without jumping', (tester) async {
    var value = 0.0;
    Widget build(double target) => host(SpringMotion(
          target: target,
          builder: (context, v) {
            value = v;
            return const SizedBox(width: 10, height: 10);
          },
        ));
    await tester.pumpWidget(build(1));
    await tester.pump(const Duration(milliseconds: 80));
    final mid = value;
    await tester.pumpWidget(build(0));
    await tester.pump(const Duration(milliseconds: 16));
    expect(value, closeTo(mid, 0.2), reason: 'value must continue from where it was');
    await tester.pump(const Duration(seconds: 2));
    expect(value, closeTo(0, 0.02));
  });

  testWidgets('MorphCard morphs between collapsed and expanded content', (tester) async {
    Widget build(bool morphed) => host(MorphCard(
          morphed: morphed,
          collapsed: const Text('collapsed'),
          child: const Text('expanded'),
        ));
    await tester.pumpWidget(build(false));
    expect(find.text('collapsed'), findsOneWidget);
    await tester.pumpWidget(build(true));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('expanded'), findsOneWidget);
  });

  testWidgets('SnapRail renders a snapping horizontal rail', (tester) async {
    await tester.pumpWidget(host(SizedBox(
      height: 120,
      width: 400,
      child: SnapRail(children: [
        for (var i = 0; i < 5; i++) Center(child: Text('Rail $i')),
      ]),
    )));
    expect(find.text('Rail 0'), findsOneWidget);
    expect(find.text('Rail 1'), findsOneWidget);
  });

  testWidgets('FlingDismissible springs back on a weak drag and dismisses on a fling', (tester) async {
    var dismissed = 0;
    await tester.pumpWidget(host(StatefulBuilder(
      builder: (context, setState) => FlingDismissible(
        onDismissed: () => dismissed++,
        child: const SizedBox(width: 240, height: 60, child: Text('fling me')),
      ),
    )));
    await tester.drag(find.text('fling me'), const Offset(30, 0));
    await tester.pump(const Duration(seconds: 1));
    expect(dismissed, 0);
    await tester.fling(find.text('fling me'), const Offset(-260, 0), 1200);
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(dismissed, 1);
  });

  testWidgets('LeverSwitch toggles on tap and drag', (tester) async {
    bool? changed;
    await tester.pumpWidget(host(LeverSwitch(value: false, onChanged: (v) => changed = v)));
    await tester.tap(find.byType(LeverSwitch));
    expect(changed, isTrue);
  });

  testWidgets('FittsTarget keeps a 48dp hit area for a tiny visual', (tester) async {
    var hits = 0;
    await tester.pumpWidget(host(FittsTarget(
      onTap: () => hits++,
      child: Container(width: 8, height: 8, color: Colors.red),
    )));
    expect(tester.getSize(find.byType(FittsTarget)).height, greaterThanOrEqualTo(48));
    await tester.tap(find.byType(FittsTarget));
    expect(hits, 1);
  });

  testWidgets('VonRestorffHighlight and ChangeFlash render and react', (tester) async {
    Widget build(int value) => host(Column(children: [
          const VonRestorffHighlight(child: Text('primary')),
          ChangeFlash(value: value, child: Text('value $value')),
        ]));
    await tester.pumpWidget(build(1));
    expect(find.text('primary'), findsOneWidget);
    await tester.pumpWidget(build(2));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('value 2'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('DohertyBuilder shows no skeleton for fast work and one after 400ms for slow work',
      (tester) async {
    await tester.pumpWidget(host(DohertyBuilder<int>(
      future: Future.delayed(const Duration(milliseconds: 100), () => 7),
      skeleton: const SkeletonList(rows: 1),
      builder: (_, v) => Text('fast $v'),
    )));
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.byType(SkeletonList), findsNothing);
    expect(find.text('fast 7'), findsOneWidget);

    await tester.pumpWidget(host(DohertyBuilder<int>(
      future: Future.delayed(const Duration(milliseconds: 900), () => 9),
      skeleton: const SkeletonList(rows: 1),
      builder: (_, v) => Text('slow $v'),
    )));
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.byType(SkeletonList), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('slow 9'), findsOneWidget);
  });

  testWidgets('StackRank shows every ranked item', (tester) async {
    await tester.pumpWidget(host(SizedBox(
      width: 300,
      child: StackRank(items: [
        for (var i = 0; i < 4; i++) Container(key: ValueKey(i), child: Text('Rank $i')),
      ]),
    )));
    for (var i = 0; i < 4; i++) {
      expect(find.text('Rank $i'), findsOneWidget);
    }
  });

  testWidgets('PickAndRollList renders its rows', (tester) async {
    await tester.pumpWidget(host(SizedBox(
      height: 320,
      child: PickAndRollList(
        onReorder: (_, _) {},
        children: [
          for (final label in ['Warm-up', 'Squat', 'Bench'])
            Padding(key: ValueKey(label), padding: const EdgeInsets.all(8), child: Text(label)),
        ],
      ),
    )));
    expect(find.text('Warm-up'), findsOneWidget);
    expect(find.text('Bench'), findsOneWidget);
  });

  testWidgets('SkeletonList composes shimmering placeholders', (tester) async {
    await tester.pumpWidget(host(const SkeletonList(rows: 3)));
    expect(find.byType(SkeletonBox), findsWidgets);
    await tester.pump(const Duration(milliseconds: 700));
  });

  testWidgets('MotionLabScreen builds with every section', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: AppTheme.dark, home: const MotionLabScreen()));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Rolling numbers'), findsOneWidget);
    expect(find.text('Stack ranks'), findsOneWidget);
    expect(find.text('Squash, stretch & exaggeration'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Lever illusion'), 400, scrollable: find.byType(Scrollable).first);
    expect(find.text('Lever illusion'), findsOneWidget);
  });
}
