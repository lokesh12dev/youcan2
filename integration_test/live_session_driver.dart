import 'dart:async';
import 'dart:io';

import 'package:flutter_driver/flutter_driver.dart';

/// Verifies that a previously authenticated session is restored on relaunch.
/// Run with the same dart-defines as the sign-in driver.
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
    await Future<void>.delayed(const Duration(seconds: 20));
    var welcomeShown = false;
    try {
      await driver.waitFor(find.byValueKey('auth-google'), timeout: const Duration(seconds: 3));
      welcomeShown = true;
    } catch (_) {
      // Expected: the restored session skips the welcome screen.
    }
    await capture('restored');
    if (welcomeShown) throw StateError('SESSION_NOT_RESTORED: the welcome screen was shown after relaunch');
    stdout.writeln('SESSION_RESTORE_OK: welcome absent after relaunch');
  } finally {
    await driver.close();
  }
}
