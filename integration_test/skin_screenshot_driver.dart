import 'dart:convert';
import 'dart:io';

import 'package:flutter_driver/flutter_driver.dart';

Future<void> main() async {
  final driver = await FlutterDriver.connect();
  final directory = Directory(Platform.environment['YOUCAN_TEST_SCREENSHOTS'] ?? 'build/skin-screenshots');
  await directory.create(recursive: true);
  const timeout = Duration(seconds: 15);
  final simulator = Platform.environment['YOUCAN_TEST_SIMULATOR'] ?? 'booted';
  Future<void> screenshot(String name) async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    final result = await Process.run('xcrun', [
      'simctl',
      'io',
      simulator,
      'screenshot',
      '${directory.path}/$name.png',
    ]);
    if (result.exitCode != 0) throw StateError('${result.stderr}');
  }

  Future<void> reveal(SerializableFinder target, {double dy = -340}) async {
    await driver.scrollUntilVisible(find.byType('CustomScrollView'), target, dyScroll: dy, timeout: timeout);
  }

  Future<Map<String, dynamic>> diary() async =>
      jsonDecode(await driver.requestData('diary', timeout: timeout)) as Map<String, dynamic>;

  try {
    await driver.waitForCondition(const FirstFrameRasterized(), timeout: timeout);
    await driver.requestData('home', timeout: timeout);
    final skinEntry = find.text('Skin & Nutrition');
    await driver.waitFor(skinEntry, timeout: timeout);
    await screenshot('iphone17-home');
    await driver.scrollIntoView(skinEntry, timeout: timeout);
    await driver.tap(skinEntry, timeout: timeout);
    await driver.waitFor(find.text('Start assessment'), timeout: timeout);
    await screenshot('iphone17-skin-rebuild-explore');
    await reveal(find.text('Explore by topic'));
    await screenshot('iphone17-skin-explore-grid');
    await reveal(find.text('Make sense of a morning and evening routine'));
    await driver.tap(find.text('Make sense of a morning and evening routine'), timeout: timeout);
    await driver.waitFor(find.text('Take stock'), timeout: timeout);
    await screenshot('iphone17-skin-rebuild-article');
    await driver.tap(find.byTooltip('Back'), timeout: timeout);
    for (final (name, expected, slug) in [
      ('Daily Routines', 'Basic AM/PM Skincare Routine', 'daily-routines'),
      ('Food Recipes', 'Greek Yogurt Bowl with Berries & Nuts', 'food-recipes'),
      ('Glow Drinks', 'Green Tea Citrus Infusion', 'glow-drinks'),
      ('Diet Plans', 'Build a flexible meal outline', 'diet-plans'),
      ('Homemade Face Masks', 'Why kitchen ingredients are different on skin', 'homemade-masks'),
      ('Commercial Face Masks', 'How to Read a Sheet Mask Label', 'commercial-masks'),
      ('Skincare Products', 'How to Choose and Use Sunscreen', 'skincare-products'),
      ('Ingredient Library', 'Plain Greek yogurt', 'ingredient-library'),
    ]) {
      final category = find.text(name);
      await reveal(category);
      await driver.tap(category, timeout: timeout);
      await driver.waitFor(find.text(expected), timeout: timeout);
      await screenshot('iphone17-category-$slug');
      if (slug == 'food-recipes') {
        await driver.tap(find.text(expected), timeout: timeout);
        final logServing = find.text('Log serving');
        await reveal(logServing);
        await driver.tap(logServing, timeout: timeout);
        await driver.waitFor(find.text('1×'), timeout: timeout);
        await driver.tap(find.byTooltip('Increase'), timeout: timeout);
        await driver.tap(find.byTooltip('Increase'), timeout: timeout);
        await driver.waitFor(find.text('2×'), timeout: timeout);
        await driver.waitFor(find.text('614 g'), timeout: timeout);
        await screenshot('iphone17-recipe-scaled');
        final before = await diary();
        final confirm = find.text('Confirm log');
        await driver.scrollIntoView(confirm, timeout: timeout);
        await driver.tap(confirm, timeout: timeout);
        final view = find.text('View log');
        await reveal(view);
        final added = (await diary())..removeWhere((id, _) => before.containsKey(id));
        if (added.length != 1 || added.values.single != 614) {
          throw StateError('Expected one new 614 g diary entry, got ${added.values.toList()}.');
        }
        await driver.tap(view, timeout: timeout);
        await screenshot('iphone17-diary-entry');
        final saveEntry = find.text('SAVE');
        await driver.scrollIntoView(saveEntry, timeout: timeout);
        await driver.tap(saveEntry, timeout: timeout);
        await driver.tap(find.text('Undo'), timeout: timeout);
        if (jsonEncode(await diary()) != jsonEncode(before)) {
          throw StateError('Undo did not remove the recipe entry.');
        }
        await reveal(find.byTooltip('Back'), dy: 350);
        await driver.tap(find.byTooltip('Back'), timeout: timeout);
      }
      await driver.tap(find.byTooltip('Back'), timeout: timeout);
    }
    await reveal(find.text('Start assessment'), dy: 340);
    await driver.tap(find.text('Start assessment'), timeout: timeout);
    await screenshot('iphone17-assessment');
    await driver.tap(find.text('Skip assessment'), timeout: timeout);
    await screenshot('iphone17-routine-preview');
    await driver.tap(find.byValueKey('skin-personal-AM'), timeout: timeout);
    await driver.enterText('My usual morning care', timeout: timeout);
    await driver.tap(find.text('Save routine'), timeout: timeout);
    await driver.tap(find.text('AM'), timeout: timeout);
    await driver.waitFor(find.text('My usual morning care'), timeout: timeout);
    await driver.tap(find.text('DONE'), timeout: timeout);
    await driver.waitFor(find.text('Undo'), timeout: timeout);
    await screenshot('iphone17-skin-rebuild-checklist');
    await driver.tap(find.text('Undo'), timeout: timeout);

    await driver.requestData('video', timeout: timeout);
    await driver.waitFor(find.byTooltip('Play'), timeout: timeout);
    await driver.waitForAbsent(find.byTooltip('Captions'), timeout: timeout);
    await driver.tap(find.byTooltip('Play'), timeout: timeout);
    await driver.tap(find.byTooltip('Pause'), timeout: timeout);
    await driver.requestData('rapidSeek', timeout: timeout);
    final deadline = DateTime.now().add(timeout);
    while (await driver.requestData('action', timeout: timeout) != '1') {
      if (DateTime.now().isAfter(deadline)) throw StateError('Latest chapter did not reach the live action.');
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    await screenshot('iphone17-test-video');
    stdout.writeln(
      'iOS member: eight categories, routine completion and Undo, and 2× recipe diary write and Undo passed.',
    );
    stdout.writeln('iOS fixture: player and chapter seeking passed.');
  } finally {
    await driver.close();
  }
}
