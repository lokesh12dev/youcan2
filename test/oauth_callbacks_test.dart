import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:youcan/auth/oauth_callbacks.dart';

void main() {
  final link = Uri.parse('youcan://auth-callback?rotating_token_nonce=test');

  test('pre-init callback is queued and exchanged once when auth attaches', () async {
    final callbacks = OAuthCallbacks();
    addTearDown(callbacks.dispose);
    var calls = 0;
    await callbacks.receive(link);
    await callbacks.receive(link);
    expect(callbacks.stateOf(link), OAuthCallbackState.queued);
    await callbacks.attach((_, _) async {
      calls++;
      return OAuthCallbackState.consumed;
    });
    await callbacks.receive(link);
    expect(calls, 1);
    expect(callbacks.stateOf(link), OAuthCallbackState.consumed);
  });

  test('duplicate during exchange and different callbacks cannot exchange concurrently', () async {
    final callbacks = OAuthCallbacks();
    addTearDown(callbacks.dispose);
    final release = Completer<void>();
    var calls = 0;
    var concurrent = 0;
    await callbacks.attach((_, _) async {
      expect(++concurrent, 1);
      calls++;
      await release.future;
      concurrent--;
      return OAuthCallbackState.consumed;
    });
    final first = callbacks.receive(link);
    await callbacks.receive(link);
    final second = callbacks.receive(Uri.parse('$link-2'));
    expect(calls, 1);
    release.complete();
    await Future.wait([first, second]);
    expect(calls, 2);
  });

  test('failed exchange is not consumed or replayed by duplicate delivery', () async {
    final callbacks = OAuthCallbacks();
    addTearDown(callbacks.dispose);
    var calls = 0;
    await callbacks.attach((_, _) async {
      calls++;
      throw StateError('rejected');
    });
    await callbacks.receive(link);
    await callbacks.receive(link);
    expect(calls, 1);
    expect(callbacks.stateOf(link), OAuthCallbackState.failed);
  });

  test('retryable exchange requires explicit retry', () async {
    final callbacks = OAuthCallbacks();
    addTearDown(callbacks.dispose);
    var calls = 0;
    await callbacks.attach(
      (_, _) async => ++calls == 1 ? OAuthCallbackState.retryable : OAuthCallbackState.consumed,
    );
    await callbacks.receive(link);
    await callbacks.receive(link);
    expect(calls, 1);
    await callbacks.receive(link, retry: true);
    expect(calls, 2);
    expect(callbacks.stateOf(link), OAuthCallbackState.consumed);
  });

  test('logout invalidates queued and delayed callbacks', () async {
    final callbacks = OAuthCallbacks();
    addTearDown(callbacks.dispose);
    await callbacks.receive(link);
    await callbacks.invalidate();
    await callbacks.attach((_, _) async => fail('must not exchange after logout'));
    await callbacks.receive(Uri.parse('$link-delayed'));
    expect(callbacks.stateOf(link), OAuthCallbackState.invalidatedByLogout);
    expect(callbacks.stateOf(Uri.parse('$link-delayed')), OAuthCallbackState.invalidatedByLogout);
  });

  test('logout waits for in-flight exchange and prevents its reconciliation', () async {
    final callbacks = OAuthCallbacks();
    addTearDown(callbacks.dispose);
    final release = Completer<void>();
    var activated = false;
    var loggedOut = false;
    await callbacks.attach((_, isCurrent) async {
      await release.future;
      if (isCurrent()) activated = true;
      return OAuthCallbackState.consumed;
    });
    final processing = callbacks.receive(link);
    final logout = callbacks.invalidate().then((_) => loggedOut = true);
    expect(callbacks.stateOf(link), OAuthCallbackState.invalidatedByLogout);
    expect(loggedOut, isFalse);
    release.complete();
    await Future.wait([processing, logout]);
    expect(activated, isFalse);
    expect(loggedOut, isTrue);
  });

  test('cancelled attempt stays cancelled after starting a new one', () async {
    final callbacks = OAuthCallbacks();
    addTearDown(callbacks.dispose);
    await callbacks.receive(link);
    await callbacks.invalidate(logout: false);
    callbacks.beginAttempt();
    await callbacks.attach((_, _) async => OAuthCallbackState.consumed);
    await callbacks.receive(link);
    expect(callbacks.stateOf(link), OAuthCallbackState.cancelled);
    final next = Uri.parse('$link-new');
    await callbacks.receive(next);
    expect(callbacks.stateOf(next), OAuthCallbackState.consumed);
  });
}
