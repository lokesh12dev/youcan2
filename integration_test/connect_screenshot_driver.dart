import 'dart:async';
import 'dart:io';

import 'package:flutter_driver/flutter_driver.dart';

Future<void> main() async {
  final driver = await FlutterDriver.connect(dartVmServiceUrl: Platform.environment['VM_SERVICE_URL']);
  final directory = Directory(Platform.environment['YOUCAN_TEST_SCREENSHOTS'] ?? 'build/connect-screenshots');
  await directory.create(recursive: true);
  const timeout = Duration(seconds: 60);
  final simulator = Platform.environment['YOUCAN_TEST_SIMULATOR'] ?? 'booted';
  Future<void> capture(String name) async {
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

  try {
    await driver.waitForCondition(const FirstFrameRasterized(), timeout: timeout);
    await driver.setSemantics(true, timeout: timeout);
    final connect = find.bySemanticsLabel('Connect');
    final google = find.byValueKey('auth-google');

    Future<bool> appears(SerializableFinder finder, {Duration wait = const Duration(seconds: 2)}) async {
      try {
        await driver.waitFor(finder, timeout: wait);
        return true;
      } on DriverError {
        return false;
      }
    }

    // Resolve the root gate before touching Connect: either the shell is
    // signed in or the Google-only welcome is shown. Keep waiting only while
    // Clerk is still restoring.
    Future<bool> rootSignedIn() async {
      final deadline = DateTime.now().add(timeout);
      while (DateTime.now().isBefore(deadline)) {
        if (await appears(connect)) return true;
        if (await appears(google)) return false;
      }
      throw StateError('Root authentication neither restored nor showed the Google welcome.');
    }

    if (!await rootSignedIn()) {
      await capture('iphone17-root-welcome');
      if (Platform.environment['YOUCAN_TEST_GOOGLE'] != '1') {
        stdout.writeln('SIGN_IN_REQUIRED: Google-only welcome shown. Set YOUCAN_TEST_GOOGLE=1 to start OAuth.');
        return;
      }
      await driver.tap(google, timeout: timeout);
      stdout.writeln('OWNER_ACTION: complete Google account selection in the simulator browser.');
      await driver.waitFor(connect, timeout: const Duration(minutes: 10));
    }

    await driver.requestData('home', timeout: timeout);
    await driver.waitFor(connect, timeout: timeout);
    await capture('iphone17-home');
    await driver.tap(connect, timeout: timeout);

    // Resolve the role from the workspace that actually opened.
    final trainerWorkspace = find.text('Trainer workspace');
    final clientWorkspace = find.text('Personal trainer');
    final roleDeadline = DateTime.now().add(timeout);
    bool? isTrainer;
    while (DateTime.now().isBefore(roleDeadline) && isTrainer == null) {
      if (await appears(trainerWorkspace, wait: const Duration(seconds: 1))) {
        isTrainer = true;
      } else if (await appears(clientWorkspace, wait: const Duration(seconds: 1))) {
        isTrainer = false;
      }
    }
    if (isTrainer == null) {
      await capture('iphone17-connect-unresolved');
      throw StateError('Connect opened without a recognizable member or trainer workspace.');
    }
    final trainer = isTrainer;
    final configuredRole = Platform.environment['YOUCAN_TEST_ROLE'] ?? 'client';
    final role = trainer ? 'trainer' : configuredRole;
    final workspace = trainer ? trainerWorkspace : clientWorkspace;
    final checkInTitle = Platform.environment['YOUCAN_TEST_CHECK_IN'];
    const checkInQuestion = 'How did your workouts feel this week?';
    const checkInAnswer = 'The test workout felt manageable.';
    final message = Platform.environment['YOUCAN_TEST_MESSAGE'];
    await driver.runUnsynchronized(() async {
        await driver.waitFor(workspace, timeout: timeout);
        stdout.writeln('iOS: $role workspace opened.');
        await driver.tap(find.byTooltip('Back'), timeout: timeout);
        await driver.waitFor(connect, timeout: timeout);
        await driver.tap(connect, timeout: timeout);
        await driver.waitFor(workspace, timeout: timeout);
        stdout.writeln('iOS: $role session restored after returning from Home.');
        await capture('iphone17-$role-workspace');
        if (trainer) {
          await driver.tap(find.text('Clients'), timeout: timeout);
          await driver.waitFor(find.text('Connect Client A'), timeout: timeout);
          await capture('iphone17-trainer-clients');
        }
        await driver.tap(find.text('Connect'), timeout: timeout);
        await driver.waitFor(find.text('Conversations'), timeout: timeout);
        if (role == 'outsider') {
          await driver.waitFor(find.text('Start a conversation'), timeout: timeout);
          await driver.waitForAbsent(find.text('Trainer workspace'), timeout: timeout);
          await capture('iphone17-outsider-inbox');
        } else {
          final peer = find.text(trainer ? 'Connect Client A' : 'Connect Trainer B');
          await driver.waitFor(peer, timeout: timeout);
          await driver.tap(peer, timeout: timeout);
          await driver.waitFor(find.byTooltip('Attach media or coaching'), timeout: timeout);
          if (message != null) {
            if (!trainer) {
              final composer = find.byValueKey('connect-composer');
              await driver.tap(composer, timeout: timeout);
              await driver.enterText(message, timeout: timeout);
              await driver.tap(find.byTooltip('Send message'), timeout: timeout);
              await driver.waitFor(composer, timeout: timeout);
            }
            await driver.waitFor(find.text(message), timeout: timeout);
          }
          if (message != null) await capture('iphone17-$role-thread');
          if (checkInTitle != null && trainer) {
            await driver.tap(find.byTooltip('Attach media or coaching'), timeout: timeout);
            final request = find.text('Request a check-in');
            await driver.scrollIntoView(request, timeout: timeout);
            await driver.tap(request, timeout: timeout);
            await driver.tap(find.byValueKey('connect-field-title'), timeout: timeout);
            await driver.enterText(checkInTitle, timeout: timeout);
            final send = find.text('Send request');
            await driver.scrollIntoView(send, timeout: timeout);
            await driver.tap(send, timeout: timeout);
            await driver.waitFor(find.text(checkInTitle), timeout: timeout);
            await capture('iphone17-trainer-check-in');
          }
          if (checkInTitle != null && role == 'client' && message == null) {
            await driver.waitFor(find.text(checkInTitle), timeout: timeout);
            final respond = find.text('Respond');
            await driver.scrollIntoView(respond, timeout: timeout);
            await driver.tap(respond, timeout: timeout);
            final question = find.byValueKey('connect-field-0');
            await driver.scrollIntoView(question, timeout: timeout);
            await driver.tap(question, timeout: timeout);
            await driver.enterText(checkInAnswer, timeout: timeout);
            final send = find.text('Send responses');
            await driver.scrollIntoView(send, timeout: timeout);
            await driver.tap(send, timeout: timeout);
            await driver.waitFor(find.text('Check-in response'), timeout: timeout);
            await driver.waitFor(find.text('$checkInQuestion\n$checkInAnswer'), timeout: timeout);
            await capture('iphone17-client-check-in-response');
          }
          await driver.tap(find.byTooltip('Back'), timeout: timeout);
        }
        await driver.tap(find.text('Profile'), timeout: timeout);
        final signOut = find.text('Sign out');
        await driver.scrollIntoView(signOut, timeout: timeout);
        await driver.tap(signOut, timeout: timeout);
        await driver.waitFor(google, timeout: timeout);
        await capture('iphone17-$role-signed-out');
      });
      if (role == 'outsider') {
        stdout.writeln('iOS: unapproved Clerk account opened an empty client workspace and signed out.');
        return;
      }
      stdout.writeln('iOS: $role workspace, session restore, native message timeline and sign-out passed.');
      if (message != null) {
        stdout.writeln(
          trainer
              ? 'Trainer received the simulator test message.'
              : 'Client sent the simulator test message.',
        );
      }
      return;
  } on DriverError {
    await capture('iphone17-driver-failure');
    rethrow;
  } finally {
    await driver.close();
  }
}
