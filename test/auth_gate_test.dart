import 'dart:convert';
import 'dart:io';

import 'package:clerk_auth/clerk_auth.dart' as clerk;
import 'package:clerk_flutter/clerk_flutter.dart';
// The cache interface is not re-exported by the pinned beta SDK; only tests
// need it, to avoid touching the real documents directory.
// ignore: implementation_imports
import 'package:clerk_flutter/src/utils/clerk_file_cache.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' show ByteStream, Response;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:youcan/app/youcan_app.dart';
import 'package:youcan/auth/youcan_auth.dart';
import 'package:youcan/screens/nutrition/skin_hub.dart';
import 'package:youcan/services/local_store.dart';
import 'package:youcan/state/fit_state.dart';
import 'package:youcan/theme/app_theme.dart';

const _publishableKey = 'pk_test_dGVzdC5jbGVyay5kZXYk';
const _userId = 'user_youcan_test';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.ownerAccountId = null;
    fit.onboarded = false;
    fit.sessions.clear();
  });

  Future<ClerkAuthState> authState({required bool signedIn}) async {
    final clientJson = _clientJson(signedIn: signedIn);
    return ClerkAuthState.create(
      config: ClerkAuthConfig(
        publishableKey: _publishableKey,
        httpService: _TestHttpService(clientJson: clientJson),
        persistor: clerk.Persistor.none,
        fileCache: _NoFileCache(),
        sessionTokenPolling: false,
        clientRefreshPeriod: Duration.zero,
        telemetryPeriod: Duration.zero,
        loading: null,
      ),
    );
  }

  Future<void> pumpGate(WidgetTester tester, ClerkAuthState auth) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: AuthGate(authOverride: auth, child: const Text('SIGNED_IN_APP')),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
  }

  for (final width in [320.0, 375.0, 430.0, 768.0, 1440.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('welcome remains usable at ${width.toInt()}px with ${scale}x text', (tester) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final auth = await authState(signedIn: false);
        addTearDown(auth.terminate);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark,
            home: MediaQuery(
              data: MediaQueryData(size: Size(width, 800), textScaler: TextScaler.linear(scale)),
              child: AuthGate(authOverride: auth, child: const Text('APP')),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('auth-google')), findsOneWidget);
      });
    }
  }

  testWidgets('A01 fresh signed-out launch shows the welcome experience, not the app', (tester) async {
    final auth = await authState(signedIn: false);
    addTearDown(auth.terminate);
    await pumpGate(tester, auth);

    expect(find.byKey(const ValueKey('auth-google')), findsOneWidget);
    expect(find.byKey(const ValueKey('auth-phone')), findsOneWidget);
    expect(find.byKey(const ValueKey('auth-email')), findsOneWidget);
    expect(find.text('SIGNED_IN_APP'), findsNothing);
  });

  testWidgets('A02 signed-out direct access to Skin & Nutrition opens the sign-in flow', (tester) async {
    final auth = await authState(signedIn: false);
    addTearDown(auth.terminate);
    await tester.pumpWidget(YouCanApp(authOverride: auth));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byKey(const ValueKey('auth-google')), findsOneWidget);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
    navigator.pushNamed(SkinHub.routeName);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Sign in to continue'), findsOneWidget);
    expect(find.byType(SkinHub), findsNothing);
  });

  testWidgets('A02b a destination requested before sign-in resumes after sign-in', (tester) async {
    final auth = await authState(signedIn: false);
    addTearDown(auth.terminate);
    await tester.pumpWidget(YouCanApp(authOverride: auth));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    final navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
    navigator.pushNamed(SkinHub.routeName);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Sign in to continue'), findsOneWidget);

    auth.client = _clientFrom(_clientJson(signedIn: true));
    auth.update();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(SkinHub), findsOneWidget);
  });

  testWidgets('A10 a restored valid session opens the app without another sign-in', (tester) async {
    final auth = await authState(signedIn: true);
    addTearDown(auth.terminate);
    await pumpGate(tester, auth);

    expect(find.text('SIGNED_IN_APP'), findsOneWidget);
    expect(find.byKey(const ValueKey('auth-google')), findsNothing);
  });

  testWidgets('A11 losing the session removes an open protected route', (tester) async {
    final auth = await authState(signedIn: true);
    addTearDown(auth.terminate);
    await tester.pumpWidget(YouCanApp(authOverride: auth));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    final navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
    navigator.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('PROTECTED_SCREEN'))));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('PROTECTED_SCREEN'), findsOneWidget);

    auth.client = _clientFrom(_clientJson(signedIn: false));
    auth.update();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byKey(const ValueKey('auth-google'), skipOffstage: false), findsOneWidget);
    expect(find.text('PROTECTED_SCREEN'), findsNothing);
    expect(find.byKey(const ValueKey('auth-google')), findsOneWidget);
  });

  testWidgets('OAuth completion never re-activates a session after an explicit sign-out', (tester) async {
    final auth = await authState(signedIn: true);
    addTearDown(auth.terminate);
    final inactive = {..._clientJson(signedIn: true), 'last_active_session_id': null};
    auth.client = _clientFrom(inactive);

    await AuthGateState.reconcileSession(auth);

    expect(auth.client.lastActiveSessionId, isNull, reason: 'a leftover session must not be re-activated');
  });

  testWidgets('A13 another account is blocked from this device’s local records', (tester) async {
    fit.ownerAccountId = 'a_different_account';
    final auth = await authState(signedIn: true);
    addTearDown(auth.terminate);
    await pumpGate(tester, auth);

    expect(find.textContaining('belongs to another account'), findsOneWidget);
    expect(find.text('SIGNED_IN_APP'), findsNothing);
  });

  testWidgets('A14 existing local records require explicit adoption, then survive', (tester) async {
    await Store.instance.prefs!.setString('youcan_v1', '{"onboarded":true}');
    final auth = await authState(signedIn: true);
    addTearDown(auth.terminate);
    await pumpGate(tester, auth);

    expect(find.text('Keep your local progress?'), findsOneWidget);
    expect(find.text('SIGNED_IN_APP'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('owner-adopt')));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('SIGNED_IN_APP'), findsOneWidget);
    expect(fit.ownerAccountId, _userId);
    expect(Store.instance.hasSavedState, isTrue, reason: 'adoption must not erase local records');
  });
}

clerk.Client _clientFrom(Map<String, dynamic> json) =>
    clerk.Client.fromJson(jsonDecode(jsonEncode(json)) as Map<String, dynamic>);

Map<String, dynamic> _clientJson({required bool signedIn}) => signedIn
    ? {
        'object': 'client',
        'id': 'client_test',
        'sessions': [
          {
            'object': 'session',
            'id': 'sess_test',
            'status': 'active',
            'last_active_at': DateTime.now().millisecondsSinceEpoch,
            'expire_at': DateTime.now().add(const Duration(days: 1)).millisecondsSinceEpoch,
            'abandon_at': DateTime.now().add(const Duration(days: 7)).millisecondsSinceEpoch,
            'last_active_organization_id': null,
            'user': _userJson(),
            'public_user_data': {
              'first_name': 'Test',
              'last_name': 'Member',
              'profile_image_url': null,
              'image_url': null,
              'has_image': false,
              'identifier': 'member@example.com',
            },
          },
        ],
        'last_active_session_id': 'sess_test',
        'sign_in': null,
        'sign_up': null,
        'created_at': DateTime.now().millisecondsSinceEpoch,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      }
    : {
        'object': 'client',
        'id': 'client_test',
        'sessions': <Object>[],
        'last_active_session_id': null,
        'sign_in': null,
        'sign_up': null,
        'created_at': DateTime.now().millisecondsSinceEpoch,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      };

Map<String, dynamic> _userJson() => {
  'object': 'user',
  'id': _userId,
  'external_id': null,
  'username': null,
  'first_name': 'Test',
  'last_name': 'Member',
  'profile_image_url': null,
  'image_url': null,
  'has_image': false,
  'primary_email_address_id': null,
  'primary_phone_number_id': null,
  'primary_web3_wallet_id': null,
  'public_metadata': {},
  'private_metadata': {},
  'unsafe_metadata': {},
  'email_addresses': <Object>[],
  'phone_numbers': <Object>[],
  'web3_wallets': <Object>[],
  'passkeys': <Object>[],
  'organization_memberships': <Object>[],
  'create_organization_enabled': false,
  'external_accounts': <Object>[],
  'password_enabled': false,
  'two_factor_enabled': false,
  'totp_enabled': false,
  'backup_code_enabled': false,
  'last_sign_in_at': DateTime.now().millisecondsSinceEpoch,
  'banned': false,
  'locked': false,
  'lockout_expires_in_seconds': null,
  'verification_attempts_remaining': null,
  'updated_at': DateTime.now().millisecondsSinceEpoch,
  'created_at': DateTime.now().millisecondsSinceEpoch,
  'last_active_at': DateTime.now().millisecondsSinceEpoch,
  'delete_self_enabled': true,
};

class _TestHttpService implements clerk.HttpService {
  _TestHttpService({required this.clientJson});

  final Map<String, dynamic> clientJson;

  @override
  Future<void> initialize() async {}

  @override
  void terminate() {}

  @override
  Future<bool> ping(Uri uri, {required Duration timeout}) async => true;

  @override
  Future<Response> send(
    clerk.HttpMethod method,
    Uri uri, {
    Map<String, String>? headers,
    Map<String, dynamic>? params,
    String? body,
  }) async {
    if (uri.path.contains('/environment')) {
      return Response(jsonEncode(clerk.Environment().toJson()), 200);
    }
    return Response(jsonEncode({'response': clientJson, 'client': clientJson}), 200);
  }

  @override
  Future<Response> sendByteStream(
    clerk.HttpMethod method,
    Uri uri,
    ByteStream byteStream,
    int length,
    Map<String, String> headers,
  ) async =>
      Response('{}', 200);
}

class _NoFileCache implements ClerkFileCache {
  @override
  Future<void> initialize() async {}

  @override
  void terminate() {}

  @override
  Stream<File> stream(Uri uri, {Duration ttl = ClerkFileCache.defaultTTL, Map<String, String>? headers}) =>
      const Stream.empty();
}
