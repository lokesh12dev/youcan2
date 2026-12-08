import 'dart:io';

import 'package:flutter_driver/flutter_driver.dart';

/// Drives the actual iOS app using text, tooltips and keys. Each action has a
/// short timeout so a changed or missing control fails the capture.
Future<void> main(List<String> actions) async {
  final environment = Platform.environment;
  final output = Directory(environment['YOUCAN_TEST_SCREENSHOTS'] ?? 'build/connect-captures');
  await output.create(recursive: true);
  if (actions.length == 1 && actions.single == 'dual') {
    await _dual(environment, output);
    return;
  }
  if (actions.length == 1 && ['call', 'consultation'].contains(actions.single)) {
    await _call(environment, output, consultation: actions.single == 'consultation');
    return;
  }
  final driver = await FlutterDriver.connect(dartVmServiceUrl: environment['VM_SERVICE_URL']);
  const timeout = Duration(seconds: 18);
  try {
    await driver.runUnsynchronized(() async {
      for (final action in actions) {
        final [verb, ...parts] = action.split(':');
        final target = parts.join(':');
        SerializableFinder finder(String value) {
          if (value.startsWith('field=')) {
            return find.descendant(
              of: find.ancestor(
                of: find.text(value.substring(6)),
                matching: find.byType('TextField'),
                firstMatchOnly: true,
              ),
              matching: find.byType('EditableText'),
              firstMatchOnly: true,
            );
          }
          if (value.startsWith('within=')) {
            final [type, target] = value.substring(7).split('|');
            return find.descendant(of: find.byType(type), matching: finder(target), firstMatchOnly: true);
          }
          if (value.startsWith('key=')) return find.byValueKey(value.substring(4));
          if (value.startsWith('type=')) return find.byType(value.substring(5));
          if (value.startsWith('tip=')) return find.byTooltip(value.substring(4));
          if (value.startsWith('sem=')) return find.bySemanticsLabel(value.substring(4));
          return find.text(value);
        }

        switch (verb) {
          case 'home':
            await driver.requestData('home', timeout: timeout);
          case 'tap':
            await driver.tap(finder(target), timeout: timeout);
          case 'hold':
            await driver.scroll(finder(target), 0, 0, const Duration(milliseconds: 700), timeout: timeout);
          case 'wait':
            await driver.waitFor(finder(target), timeout: timeout);
          case 'absent':
            await driver.waitForAbsent(finder(target), timeout: timeout);
          case 'scroll':
            await driver.scrollIntoView(finder(target), timeout: timeout);
          case 'older':
            await driver.scroll(
              find.byType('ListView'),
              0,
              double.parse(target),
              const Duration(milliseconds: 450),
              timeout: timeout,
            );
          case 'drag':
            final separator = target.indexOf('|');
            await driver.scroll(
              finder(target.substring(separator + 1)),
              0,
              double.parse(target.substring(0, separator)),
              const Duration(milliseconds: 450),
              timeout: timeout,
            );
          case 'enter':
            await driver.enterText(target, timeout: timeout);
            await Future<void>.delayed(const Duration(milliseconds: 300));
          case 'capture':
            await Future<void>.delayed(const Duration(milliseconds: 330));
            await _capture(environment['YOUCAN_TEST_SIMULATOR'] ?? 'booted', output, target);
          default:
            throw ArgumentError('Unknown action: $verb');
        }
        stdout.writeln('$verb ${verb == 'enter' ? '…' : target}');
      }
    });
  } finally {
    await driver.close();
  }
}

Future<void> _call(Map<String, String> env, Directory output, {required bool consultation}) async {
  final client = await FlutterDriver.connect(dartVmServiceUrl: env['VM_SERVICE_URL']!);
  final trainer = await FlutterDriver.connect(dartVmServiceUrl: env['YOUCAN_TRAINER_VM_SERVICE_URL']!);
  const timeout = Duration(seconds: 30);
  Future<void> tap(FlutterDriver driver, String label) => driver.tap(find.text(label), timeout: timeout);
  Future<void> wait(FlutterDriver driver, String label) => driver.waitFor(find.text(label), timeout: timeout);
  try {
    await client.runUnsynchronized(
      () => trainer.runUnsynchronized(() async {
        await trainer.tap(find.byTooltip('Start a coaching call'), timeout: timeout);
        await tap(trainer, consultation ? 'Request a video call' : 'Request a voice call');
        await wait(client, 'Incoming request');
        await _capture(
          env['YOUCAN_TEST_SIMULATOR']!,
          output,
          consultation ? 'client-incoming-consultation' : 'client-incoming-call',
        );
        await tap(client, 'Accept');
        await Future.wait([tap(client, 'Join'), tap(trainer, 'Join')]);
        await Future.wait([wait(client, 'Connected'), wait(trainer, 'Connected')]);
        await Future.wait([
          _capture(
            env['YOUCAN_TEST_SIMULATOR']!,
            output,
            consultation ? 'client-consultation-connected' : 'client-livekit-connected',
          ),
          _capture(
            env['YOUCAN_TRAINER_SIMULATOR']!,
            output,
            consultation ? 'trainer-consultation-connected' : 'trainer-livekit-connected',
          ),
        ]);
        await tap(client, 'Leave call');
        await wait(trainer, 'Call disconnected');
        await tap(trainer, 'Leave call');
        if (consultation) return;
        await client.tap(find.byTooltip('Start a coaching call'), timeout: timeout);
        await tap(client, 'Call history');
        await wait(client, 'Incoming voice call');
        await _capture(env['YOUCAN_TEST_SIMULATOR']!, output, 'client-call-history');
      }),
    );
  } finally {
    await Future.wait([client.close(), trainer.close()]);
  }
}

Future<void> _capture(String simulator, Directory output, String name) async {
  final result = await Process.run('xcrun', [
    'simctl',
    'io',
    simulator,
    'screenshot',
    '${output.path}/$name.png',
  ]);
  if (result.exitCode != 0) throw StateError('${result.stderr}');
}

Future<void> _dual(Map<String, String> env, Directory output) async {
  final client = await FlutterDriver.connect(dartVmServiceUrl: env['VM_SERVICE_URL']!);
  final trainer = await FlutterDriver.connect(dartVmServiceUrl: env['YOUCAN_TRAINER_VM_SERVICE_URL']!);
  final clientDevice = env['YOUCAN_TEST_SIMULATOR']!;
  final trainerDevice = env['YOUCAN_TRAINER_SIMULATOR']!;
  const timeout = Duration(seconds: 12);
  final unique = DateTime.now().toUtc().toIso8601String().substring(11, 19);
  final question = 'Client live check $unique';
  final response = 'Trainer live reply $unique';
  final edited = 'Trainer live reply updated $unique';
  final field = find.byType('TextField');
  Future<void> type(FlutterDriver driver, String text) async {
    await driver.tap(field, timeout: timeout);
    await driver.enterText(text, timeout: timeout);
    await driver.waitFor(find.text(text), timeout: timeout);
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }

  Future<void> hold(FlutterDriver driver, String text) async {
    final bubble = find.descendant(of: find.byType('ConnectMessageText'), matching: find.text(text));
    await driver.waitFor(bubble, timeout: timeout);
    await driver.scroll(bubble, 0, 0, const Duration(milliseconds: 750), timeout: timeout);
  }
  Future<void> sync(FlutterDriver from, FlutterDriver to, String tooltip, String text) async {
    final watch = Stopwatch()..start();
    await from.tap(find.byTooltip(tooltip), timeout: timeout);
    await to.waitFor(find.text(text), timeout: timeout);
    stdout.writeln('$text rendered on the other open simulator in ${watch.elapsedMilliseconds} ms');
  }

  try {
    await client.runUnsynchronized(
      () => trainer.runUnsynchronized(() async {
        await client.waitFor(find.text('Connect Trainer B'), timeout: timeout);
        await trainer.waitFor(find.text('Connect Client A'), timeout: timeout);
        await type(client, question);
        await sync(client, trainer, 'Send message', question);
        await hold(trainer, question);
        await trainer.waitFor(find.text('Reply'), timeout: timeout);
        await _capture(trainerDevice, output, 'message-actions');
        await trainer.tap(find.text('Reply'), timeout: timeout);
        await type(trainer, response);
        await sync(trainer, client, 'Send message', response);
        await hold(trainer, response);
        await trainer.waitFor(find.text('Edit'), timeout: timeout);
        await trainer.tap(find.text('Edit'), timeout: timeout);
        await type(trainer, edited);
        await sync(trainer, client, 'Save edit', edited);
        await hold(client, edited);
        await client.tap(find.text('🙌'), timeout: timeout);
        await trainer.waitFor(find.text('🙌'), timeout: timeout);
        await Future.wait([
          _capture(clientDevice, output, 'two-way-client'),
          _capture(trainerDevice, output, 'two-way-trainer'),
        ]);
        stdout.writeln('Reply, edit and reaction rendered on both open threads without refresh.');
        await hold(trainer, edited);
        await trainer.tap(find.text('Pin for both participants'), timeout: timeout);
        await client.waitFor(find.text('Pinned message'), timeout: timeout);
        await client.waitFor(
          find.descendant(
            of: find.ancestor(
              of: find.text('Pinned message'),
              matching: find.byType('ListTile'),
              firstMatchOnly: true,
            ),
            matching: find.text(edited),
          ),
          timeout: timeout,
        );
        await _capture(clientDevice, output, 'pinned-message-client');
        await hold(trainer, edited);
        await trainer.tap(find.text('Unpin message'), timeout: timeout);
        await client.waitForAbsent(find.text('Pinned message'), timeout: timeout);
        stdout.writeln('Pin and unpin rendered on the other open thread.');
      }),
    );
  } finally {
    await Future.wait([client.close(), trainer.close()]);
  }
}
