import 'package:flutter_test/flutter_test.dart';
import 'package:youcan/connect/connect_workspace.dart';

void main() {
  group('Connect workspace landing tab after profile setup', () {
    test('an approved trainer lands on Profile, not the Schedule tab', () {
      expect(ConnectWorkspace.tabAfterProfile(trainer: true, preference: 'trainer'), 4);
    });

    test('the resolved role wins over the onboarding preference', () {
      expect(ConnectWorkspace.tabAfterProfile(trainer: true, preference: 'client'), 4);
    });

    test('a pending trainer applicant is still a client and lands on Profile', () {
      expect(ConnectWorkspace.tabAfterProfile(trainer: false, preference: 'trainer'), 3);
    });

    test('a client lands on My trainer', () {
      expect(ConnectWorkspace.tabAfterProfile(trainer: false, preference: 'client'), 0);
    });

    test('every landing tab is inside its role navigation', () {
      for (final trainer in [true, false]) {
        for (final preference in ['trainer', 'client']) {
          final tab = ConnectWorkspace.tabAfterProfile(trainer: trainer, preference: preference);
          expect(tab, inInclusiveRange(0, trainer ? 4 : 3));
        }
      }
    });
  });
}
