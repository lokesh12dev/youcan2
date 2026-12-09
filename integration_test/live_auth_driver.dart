import 'dart:async';
import 'dart:io';

import 'package:flutter_driver/flutter_driver.dart';

/// Drives the real, configured application on an iOS Simulator through an
/// email one-time-code sign-in. Run with:
///
/// flutter drive --driver=integration_test/live_auth_driver.dart \
///   --target=integration_test/live_auth_simulator.dart -d `<SIMULATOR_ID>` \
///   --dart-define=CLERK_PUBLISHABLE_KEY=... \
///   --dart-define=YOUCAN_CONNECT_URL=http://127.0.0.1:4175
Future<void> main() async {
  final driver = await FlutterDriver.connect(dartVmServiceUrl: Platform.environment['VM_SERVICE_URL']);
  const timeout = Duration(seconds: 120);
  final simulator = Platform.environment['YOUCAN_TEST_SIMULATOR'] ?? 'booted';
  final directory = Directory(Platform.environment['YOUCAN_TEST_SCREENSHOTS'] ?? 'build/live-auth');
  await directory.create(recursive: true);

  Future<void> capture(String name) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    await Process.run('xcrun', ['simctl', 'io', simulator, 'screenshot', '${directory.path}/$name.png']);
  }

  try {
    await driver.waitForCondition(const FirstFrameRasterized(), timeout: timeout);

    await capture('startup');
    final welcome = find.byValueKey('auth-email');
    await driver.waitFor(welcome, timeout: const Duration(seconds: 45));
    await capture('welcome');

    await driver.tap(welcome);
    final emailField = find.byValueKey('youcan-auth-email');
    await driver.waitFor(emailField, timeout: timeout);
    await driver.tap(emailField);
    await driver.enterText('youcan-client-dec08-connect+clerk_test@example.com');
    await driver.tap(find.text('Send verification code'));

    final codeField = find.byValueKey('youcan-auth-otp');
    await driver.waitFor(codeField, timeout: timeout);
    await capture('code-sent');
    await driver.tap(codeField);
    await driver.enterText('424242');
    await driver.tap(find.text('Verify and continue'));

    // The gate only removes the welcome after Clerk establishes a session.
    await driver.waitForAbsent(welcome, timeout: timeout);
    await capture('signed-in');
    stdout.writeln('LIVE_AUTH_OK: welcome removed after email OTP');
  } finally {
    await driver.close();
  }
}
