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
    await driver.requestData('home', timeout: timeout);
    final connect = find.bySemanticsLabel('Connect');
    await driver.waitFor(connect, timeout: timeout);
    await capture('iphone17-home');
    final email = Platform.environment['YOUCAN_TEST_CLERK_EMAIL'];
    final role = Platform.environment['YOUCAN_TEST_ROLE'] ?? 'client';
    final checkInTitle = Platform.environment['YOUCAN_TEST_CHECK_IN'];
    const checkInQuestion = 'How did your workouts feel this week?';
    const checkInAnswer = 'The test workout felt manageable.';
    final trainer = role == 'trainer';
    final roleSwitch = find.text('As a trainer');
    final workspace = find.text(trainer ? 'Trainer workspace' : 'Personal trainer');
    final clientSignIn = find.text('Client sign-in');
    final trainerSignIn = find.text('Trainer sign-in');
    await driver.tap(connect, timeout: timeout);

    Future<bool> isSignedIn() async {
      final deadline = DateTime.now().add(timeout);
      while (DateTime.now().isBefore(deadline)) {
        try {
          await driver.waitFor(workspace, timeout: const Duration(seconds: 1));
          return true;
        } on DriverError {
          try {
            await driver.waitFor(roleSwitch, timeout: const Duration(seconds: 1));
            return false;
          } on DriverError {
            // Clerk is still restoring the session.
          }
        }
      }
      throw StateError('Neither the expected $role workspace nor the welcome screen opened.');
    }

    if (email != null) {
      await driver.runUnsynchronized(() async {
        if (!await isSignedIn()) {
          if (trainer) await driver.tap(roleSwitch, timeout: timeout);
          await capture('iphone17-$role-welcome');
          final signIn = trainer ? trainerSignIn : clientSignIn;
          await driver.scrollIntoView(signIn, timeout: timeout);
          await driver.tap(signIn, timeout: timeout);
          final identifier = find.byValueKey('connect-auth-email');
          await driver.waitFor(identifier, timeout: timeout);
          await capture('iphone17-$role-sign-in');
          await driver.tap(identifier, timeout: timeout);
          await driver.enterText(email, timeout: timeout);
          final sendCode = find.text('Send verification code');
          await driver.scrollIntoView(sendCode, timeout: timeout);
          await driver.tap(sendCode, timeout: timeout);
          final code = find.byValueKey('connect-auth-otp');
          await driver.waitFor(code, timeout: timeout);
          await driver.tap(code, timeout: timeout);
          await driver.enterText('424242', timeout: timeout);
          final verify = find.text('Verify and continue');
          await driver.scrollIntoView(verify, timeout: timeout);
          await driver.tap(verify, timeout: timeout);
        }
      });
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
        await driver.waitFor(roleSwitch, timeout: timeout);
        await driver.tap(find.byTooltip('Back'), timeout: timeout);
        await driver.waitFor(connect, timeout: timeout);
      });
      if (role == 'outsider') {
        stdout.writeln('iOS: unapproved Clerk account opened an empty client workspace and signed out.');
        return;
      }
      stdout.writeln('iOS: $role workspace, Clerk session restore, native message timeline and return to Home passed.');
      if (message != null) {
        stdout.writeln(
          trainer
              ? 'Trainer received the simulator test message.'
              : 'Client sent the simulator test message.',
        );
      }
      return;
    }
    await driver.waitFor(roleSwitch, timeout: timeout);
    await capture('iphone17-connect-welcome');
    await driver.tap(roleSwitch, timeout: timeout);
    await driver.waitFor(
      find.text('The trainer workspace opens after your professional access is approved.'),
      timeout: timeout,
    );
    await capture('iphone17-trainer-preference');
    final backToTraining = find.text('Back to my training');
    await driver.scrollIntoView(backToTraining, timeout: timeout);
    await driver.tap(backToTraining, timeout: timeout);
    await driver.waitFor(connect, timeout: timeout);
    stdout.writeln('iOS: Primary navigation → Connect welcome → trainer preference → return to training passed.');
  } on DriverError {
    await capture('iphone17-driver-failure');
    rethrow;
  } finally {
    await driver.close();
  }
}
