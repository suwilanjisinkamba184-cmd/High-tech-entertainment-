import 'package:flutter_test/flutter_test.dart';
import 'package:hte_universe/src/backend/auth_session_policy.dart';

void main() {
  group('native auth ownership', () {
    test('imports a different native account before Flutter refresh', () {
      expect(
        shouldImportNativeAuthSession(
          hasNativeSession: true,
          nativeUserId: 'native-user',
          flutterUserId: 'flutter-user',
        ),
        isTrue,
      );
    });

    test('keeps the same account on the normal Flutter refresh path', () {
      expect(
        shouldImportNativeAuthSession(
          hasNativeSession: true,
          nativeUserId: 'same-user',
          flutterUserId: 'same-user',
        ),
        isFalse,
      );
    });

    test(
      'imports native session when Flutter has none or identity is unknown',
      () {
        expect(
          shouldImportNativeAuthSession(
            hasNativeSession: true,
            nativeUserId: null,
            flutterUserId: 'flutter-user',
          ),
          isTrue,
        );
        expect(
          shouldImportNativeAuthSession(
            hasNativeSession: true,
            nativeUserId: 'native-user',
            flutterUserId: null,
          ),
          isTrue,
        );
      },
    );

    test('drops delayed events for another account', () {
      expect(
        isCurrentFlutterAuthEvent(
          signedOut: false,
          eventUserId: 'old-user',
          currentUserId: 'new-user',
        ),
        isFalse,
      );
    });

    test('does not let a delayed sign-out clear a newly signed-in account', () {
      expect(
        isCurrentFlutterAuthEvent(
          signedOut: true,
          eventUserId: null,
          currentUserId: 'new-user',
        ),
        isFalse,
      );
    });

    test('accepts the current signed-out state', () {
      expect(
        isCurrentFlutterAuthEvent(
          signedOut: true,
          eventUserId: null,
          currentUserId: null,
        ),
        isTrue,
      );
    });
  });
}
