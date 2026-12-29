import 'package:flutter_test/flutter_test.dart';
import 'package:hte_universe/src/founder_access_policy.dart';

void main() {
  group('Founder Studio access policy', () {
    test('the verified active owner can access Founder Studio', () {
      expect(
        hasFounderStudioAccess(
          requestedUserId: 'owner-1',
          currentUserId: 'owner-1',
          role: 'owner',
        ),
        isTrue,
      );
    });

    test('owner role matching ignores surrounding whitespace and case', () {
      expect(
        hasFounderStudioAccess(
          requestedUserId: 'owner-1',
          currentUserId: 'owner-1',
          role: ' OWNER ',
        ),
        isTrue,
      );
    });

    test('admin and member roles cannot access Founder Studio', () {
      for (final role in ['admin', 'member', 'music_promoter', 'partner']) {
        expect(
          hasFounderStudioAccess(
            requestedUserId: 'user-1',
            currentUserId: 'user-1',
            role: role,
          ),
          isFalse,
          reason: '$role must not grant owner-only Founder Studio access',
        );
      }
    });

    test('a delayed owner response cannot grant access to another account', () {
      expect(
        hasFounderStudioAccess(
          requestedUserId: 'previous-user',
          currentUserId: 'current-user',
          role: 'owner',
        ),
        isFalse,
      );
    });

    test('signed-out and missing identities fail closed', () {
      expect(
        hasFounderStudioAccess(
          requestedUserId: null,
          currentUserId: null,
          role: 'owner',
        ),
        isFalse,
      );
      expect(
        hasFounderStudioAccess(
          requestedUserId: 'owner-1',
          currentUserId: null,
          role: 'owner',
        ),
        isFalse,
      );
      expect(
        hasFounderStudioAccess(
          requestedUserId: '',
          currentUserId: '',
          role: 'owner',
        ),
        isFalse,
      );
    });

    test('role lookup failure does not grant access', () {
      expect(
        hasFounderStudioAccess(
          requestedUserId: 'owner-1',
          currentUserId: 'owner-1',
          role: null,
        ),
        isFalse,
      );
    });
  });
}
