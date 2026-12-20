import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:youcan/auth/dev_auth.dart';
import 'package:youcan/auth/youcan_auth.dart';
import 'package:youcan/services/local_store.dart';
import 'package:youcan/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
  });

  testWidgets('development credentials unlock the app without Clerk', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: AuthGate(devAuth: true, child: const Scaffold(body: Text('DEV_APP'))),
      ),
    );
    expect(find.text('Development sign-in'), findsOneWidget);
    expect(find.text('DEV_APP'), findsNothing);

    await tester.enterText(find.byKey(const ValueKey('dev-auth-password')), 'wrong-password');
    await tester.tap(find.byKey(const ValueKey('dev-auth-submit')));
    await tester.pump();
    expect(find.text('Invalid development credentials.'), findsOneWidget);
    expect(find.text('DEV_APP'), findsNothing);

    await tester.enterText(find.byKey(const ValueKey('dev-auth-password')), devAuthPassword);
    await tester.tap(find.byKey(const ValueKey('dev-auth-submit')));
    await tester.pumpAndSettle();
    expect(find.text('DEV_APP'), findsOneWidget);
  });

  testWidgets('a stored development session skips the credential screen', (tester) async {
    SharedPreferences.setMockInitialValues({'youcan_dev_auth_session': true});
    await Store.instance.init();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: AuthGate(devAuth: true, child: const Scaffold(body: Text('DEV_APP'))),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Development sign-in'), findsNothing);
    expect(find.text('DEV_APP'), findsOneWidget);
  });
}
