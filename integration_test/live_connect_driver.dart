import 'dart:async';
import 'dart:io';

import 'package:flutter_driver/flutter_driver.dart';

/// Opens Connect after authentication and fails if a second sign-in is shown.
///
/// The app entry exposes `home` and `connect` driver commands so the check
/// does not depend on tapping animated onboarding controls.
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

  Future<bool> appears(String text, {Duration wait = const Duration(seconds: 3)}) async {
    try {
      await driver.waitFor(find.text(text), timeout: wait);
      return true;
    } catch (_) {
      return false;
    }
  }

  try {
    await driver.waitForCondition(const FirstFrameRasterized(), timeout: timeout);
    await Future<void>.delayed(const Duration(seconds: 15));

    await driver.requestData('home');
    await Future<void>.delayed(const Duration(seconds: 3));
    await driver.requestData('connect');
    await Future<void>.delayed(const Duration(seconds: 8));
    await capture('connect-shared-session');

    final shown = <String>[];
    for (final label in ['Client sign-in', 'Trainer sign-in', 'Verify your session to open Connect']) {
      if (await appears(label)) shown.add(label);
    }
    if (shown.isNotEmpty) throw StateError('SECOND_LOGIN_SHOWN: ${shown.join(', ')}');
    stdout.writeln('CONNECT_SHARED_SESSION_OK: no second sign-in');
  } finally {
    await driver.close();
  }
}
