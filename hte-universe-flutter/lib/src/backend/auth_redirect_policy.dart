import 'package:flutter/foundation.dart';

/// Selects an OAuth callback belonging to the current runtime.
///
/// Windows deliberately requires an explicitly configured URI: reusing the
/// Android package callback on desktop sends the browser to an unhandled URI.
String hteAuthRedirectUri({
  required bool isWeb,
  required TargetPlatform platform,
  required Uri webUri,
  required String windowsRedirectUri,
}) {
  if (isWeb) return webUri.toString();

  switch (platform) {
    case TargetPlatform.android:
      return 'com.hightechentertainment.app://auth-callback';
    case TargetPlatform.windows:
      final configured = Uri.tryParse(windowsRedirectUri.trim());
      if (configured == null ||
          !configured.hasScheme ||
          configured.host.isEmpty) {
        throw StateError(
          'Google sign-in on Windows requires '
          'HTE_WINDOWS_AUTH_REDIRECT_URI and a matching Supabase redirect URL.',
        );
      }
      return configured.toString();
    default:
      throw UnsupportedError(
        'Google sign-in is not configured for this platform.',
      );
  }
}
