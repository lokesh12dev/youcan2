import 'dart:async';
import 'dart:io';

import 'package:flutter_driver/flutter_driver.dart';

/// Drives the real, configured application on an iOS Simulator through an
/// Google sign-in with owner-controlled account selection. Run with:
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
    final welcome = find.byValueKey('auth-google');
    await driver.waitFor(welcome, timeout: const Duration(seconds: 45));
    await capture('welcome');

    await driver.tap(welcome);
    stdout.writeln('OWNER_ACTION: complete Google account selection in the simulator browser.');
    // Absence of the welcome is insufficient: OAuth pending also hides it.
    // Wait for the authorized root, not a cosmetic navigation change.
    await driver.waitFor(find.byValueKey('auth-signed-in-app'), timeout: const Duration(minutes: 10));
    await capture('signed-in');
    stdout.writeln('LIVE_GOOGLE_AUTH_OK: authorized app rendered after owner-controlled Google sign-in');
  } finally {
    await driver.close();
  }
}
