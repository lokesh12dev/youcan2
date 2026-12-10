import 'package:flutter_test/flutter_test.dart';
import 'package:youcan/auth/youcan_auth.dart';

void main() {
  group('local account ownership policy', () {
    test('fresh install opens without claiming data', () {
      expect(
        localOwnerDecision(owner: null, accountId: 'user_a', hasData: false),
        LocalOwnerDecision.ready,
      );
    });

    test('unowned historical data requires explicit adoption', () {
      expect(
        localOwnerDecision(owner: null, accountId: 'user_a', hasData: true),
        LocalOwnerDecision.adopt,
      );
    });

    test('the owning account keeps its records', () {
      expect(
        localOwnerDecision(owner: 'user_a', accountId: 'user_a', hasData: true),
        LocalOwnerDecision.ready,
      );
    });

    test('a different account never sees another owner’s records', () {
      expect(
        localOwnerDecision(owner: 'user_a', accountId: 'user_b', hasData: true),
        LocalOwnerDecision.blocked,
      );
    });

    test('ownership is enforced even when the current dataset looks empty', () {
      expect(
        localOwnerDecision(owner: 'user_a', accountId: 'user_b', hasData: false),
        LocalOwnerDecision.blocked,
      );
    });
  });
}
