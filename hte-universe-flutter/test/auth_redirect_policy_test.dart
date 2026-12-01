import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hte_universe/src/backend/auth_redirect_policy.dart';

void main() {
  group('hteAuthRedirectUri', () {
    test('keeps the current web URL for browser OAuth', () {
      final redirect = hteAuthRedirectUri(
        isWeb: true,
        platform: TargetPlatform.windows,
        webUri: Uri.parse('https://example.test/account'),
        windowsRedirectUri: '',
      );

      expect(redirect, 'https://example.test/account');
    });

    test('uses the existing Android application callback', () {
      final redirect = hteAuthRedirectUri(
        isWeb: false,
        platform: TargetPlatform.android,
        webUri: Uri.parse('https://example.test'),
        windowsRedirectUri: '',
      );

      expect(redirect, 'com.hightechentertainment.app://auth-callback');
    });

    test('requires an explicit Windows callback', () {
      expect(
        () => hteAuthRedirectUri(
          isWeb: false,
          platform: TargetPlatform.windows,
          webUri: Uri.parse('https://example.test'),
          windowsRedirectUri: '',
        ),
        throwsStateError,
      );
    });

    test('uses the configured Windows callback', () {
      final redirect = hteAuthRedirectUri(
        isWeb: false,
        platform: TargetPlatform.windows,
        webUri: Uri.parse('https://example.test'),
        windowsRedirectUri: 'hte-universe://auth-callback',
      );

      expect(redirect, 'hte-universe://auth-callback');
    });

    test('rejects malformed Windows callback values', () {
      expect(
        () => hteAuthRedirectUri(
          isWeb: false,
          platform: TargetPlatform.windows,
          webUri: Uri.parse('https://example.test'),
          windowsRedirectUri: 'not a callback',
        ),
        throwsStateError,
      );
    });
  });
}
