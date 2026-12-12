import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_session_policy.dart';

abstract final class HteAuthRepository {
  static SupabaseClient get _client => Supabase.instance.client;
  static const MethodChannel _nativeChannel = MethodChannel('hte.universe/navigation');
  static Future<void>? _bridgeInitialization;
  static Future<void> _nativeAuthQueue = Future<void>.value();
  static int _nativeAuthRevision = 0;

  static User? get currentUser => _client.auth.currentUser;

  static Stream<AuthState> get authChanges => _client.auth.onAuthStateChange;

  /// Keeps the Flutter and native Supabase clients on one rotating refresh-token lineage.
  /// Only one SDK auto-refreshes at a time; the latest session is copied to the inactive client.
  static Future<void> initializeNativeSessionBridge() {
    if (kIsWeb) return Future<void>.value();
    return _bridgeInitialization ??= _initializeNativeSessionBridge();
  }

  static Future<void> _initializeNativeSessionBridge() async {
    _nativeChannel.setMethodCallHandler(_handleNativeMethodCall);
    _client.auth.stopAutoRefresh();
    try {
      final existing = _client.auth.currentSession;
      final nativeSession = await _nativeChannel.invokeMapMethod<String, dynamic>('getNativeSession');
      final nativeRefreshToken = nativeSession?['refreshToken'] as String?;
      final nativeUserId = nativeSession?['userId'] as String?;
      final hasNativeSession = nativeRefreshToken != null && nativeRefreshToken.isNotEmpty;

      // The native client is the fallback authority. If it holds a different
      // account, import it before any Flutter refresh can overwrite that account.
      if (shouldImportNativeAuthSession(
        hasNativeSession: hasNativeSession,
        nativeUserId: nativeUserId,
        flutterUserId: existing?.user.id,
      )) {
        await _client.auth.setSession(nativeRefreshToken!);
        final imported = _client.auth.currentSession;
        if (imported != null) await _syncSessionToNative(imported);
      } else if (existing != null) {
        try {
          await _client.auth.refreshSession();
          final refreshed = _client.auth.currentSession;
          if (refreshed != null) await _syncSessionToNative(refreshed);
        } catch (_) {
          await _importNativeSessionIfAvailable(nativeSession);
        }
      } else {
        await _importNativeSessionIfAvailable(nativeSession);
      }
    } on MissingPluginException {
      // Non-Android targets keep their regular Flutter Supabase session.
    } catch (error) {
      debugPrint('HTE native auth synchronization deferred: $error');
    } finally {
      _client.auth.startAutoRefresh();
    }

  }

  static Future<void> syncAuthStateToNative(AuthState state) {
    final revision = ++_nativeAuthRevision;
    final next = _nativeAuthQueue.then((_) async {
      if (revision != _nativeAuthRevision) return;
      final current = _client.auth.currentSession;
      final signedOut = state.event == AuthChangeEvent.signedOut;
      if (!isCurrentFlutterAuthEvent(
        signedOut: signedOut,
        eventUserId: state.session?.user.id,
        currentUserId: current?.user.id,
      )) {
        return;
      }
      if (signedOut) {
        await _syncSignedOutToNative();
      } else if (current != null) {
        // Always send the current session, not a possibly stale event snapshot.
        await _syncSessionToNative(current);
      }
    });
    _nativeAuthQueue = next.then<void>((_) {}, onError: (Object error, StackTrace stack) {
      debugPrint('HTE native auth queue deferred: $error');
    });
    return next;
  }

  static Future<void> _importNativeSessionIfAvailable([
    Map<String, dynamic>? knownNativeSession,
  ]) async {
    final nativeSession = knownNativeSession ??
        await _nativeChannel.invokeMapMethod<String, dynamic>('getNativeSession');
    final refreshToken = nativeSession?['refreshToken'] as String?;
    if (refreshToken == null || refreshToken.isEmpty) return;
    await _client.auth.setSession(refreshToken);
    final imported = _client.auth.currentSession;
    if (imported != null) await _syncSessionToNative(imported);
  }

  static Map<String, Object?> _sessionPayload(Session session) => {
        'accessToken': session.accessToken,
        'refreshToken': session.refreshToken,
      };

  static Future<void> _syncSessionToNative(Session session) async {
    try {
      await _nativeChannel.invokeMethod<void>('syncAuthSession', _sessionPayload(session));
    } on MissingPluginException {
      // The native bridge is unavailable on this target.
    } on PlatformException catch (error) {
      debugPrint('HTE native session sync deferred: ${error.code}');
    }
  }

  static Future<void> _syncSignedOutToNative() async {
    try {
      await _nativeChannel.invokeMethod<void>('syncAuthSession', {'signedOut': true});
    } on MissingPluginException {
      // The native bridge is unavailable on this target.
    } on PlatformException {
      // The local Flutter sign-out remains authoritative.
    }
  }

  static Future<void> openMemberCenter({required bool backendConfigured}) async {
    if (!backendConfigured || kIsWeb) {
      await _nativeChannel.invokeMethod<void>('openMemberCenter');
      return;
    }
    await initializeNativeSessionBridge();
    _client.auth.stopAutoRefresh();
    try {
      if (_client.auth.currentSession != null) {
        try {
          await _client.auth.refreshSession();
        } catch (_) {
          await _importNativeSessionIfAvailable();
        }
      }
      final session = _client.auth.currentSession;
      await _nativeChannel.invokeMethod<void>(
        'openMemberCenter',
        session == null ? null : _sessionPayload(session),
      );
    } catch (_) {
      _client.auth.startAutoRefresh();
      rethrow;
    }
  }

  static Future<void> _handleNativeMethodCall(MethodCall call) async {
    if (call.method != 'memberCenterSessionUpdated') return;
    final payload = Map<String, dynamic>.from(
      call.arguments as Map? ?? const <String, dynamic>{},
    );
    final revision = ++_nativeAuthRevision;
    final next = _nativeAuthQueue.then((_) async {
      if (revision != _nativeAuthRevision) return;
      _client.auth.stopAutoRefresh();
      try {
        if (payload['signedOut'] == true) {
          // Native Member Center has already cleared its own session.
          await _client.auth.signOut(scope: SignOutScope.local);
        } else {
          final refreshToken = payload['refreshToken'] as String?;
          if (refreshToken != null && refreshToken.isNotEmpty) {
            await _client.auth.setSession(refreshToken);
            final session = _client.auth.currentSession;
            final expectedUserId = payload['userId'] as String?;
            if (session != null &&
                (expectedUserId == null || session.user.id == expectedUserId)) {
              await _syncSessionToNative(session);
            }
          }
        }
      } catch (error) {
        debugPrint('HTE Member Center session return deferred: $error');
      } finally {
        _client.auth.startAutoRefresh();
      }
    });
    _nativeAuthQueue = next.then<void>((_) {}, onError: (Object error, StackTrace stack) {
      debugPrint('HTE native auth queue deferred: $error');
    });
    await next;
  }

  static Future<void> signInWithPassword({
    required String email,
    required String password,
  }) async {
    if (email.trim().isEmpty || password.isEmpty) {
      throw const AuthException('Enter your email address and password.');
    }
    await _client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  static Future<void> signUp({
    required String email,
    required String password,
  }) async {
    if (email.trim().isEmpty || password.length < 8) {
      throw const AuthException('Enter an email and a password with at least 8 characters.');
    }
    await _client.auth.signUp(
      email: email.trim(),
      password: password,
    );
  }

  static Future<void> signInWithGoogle() async {
    final redirectTo = kIsWeb
        ? Uri.base.toString()
        : 'com.hightechentertainment.app://flutter-auth-callback';
    await _client.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: redirectTo,
    );
  }

  static Future<void> signOut() => _client.auth.signOut();
}


/// Owns the auth listener for the lifetime of the Flutter application.
class HteAuthSessionSyncHost extends StatefulWidget {
  const HteAuthSessionSyncHost({super.key, required this.child});

  final Widget child;

  @override
  State<HteAuthSessionSyncHost> createState() => _HteAuthSessionSyncHostState();
}

class _HteAuthSessionSyncHostState extends State<HteAuthSessionSyncHost> {
  // The subscription is owned by this State and cancelled in dispose().
  // ignore: cancel_subscriptions
  StreamSubscription<AuthState>? _subscription;
  AuthState? _pendingState;
  bool _bridgeReady = false;

  @override
  void initState() {
    super.initState();
    _subscription = HteAuthRepository.authChanges.listen((state) {
      if (_bridgeReady) {
        unawaited(HteAuthRepository.syncAuthStateToNative(state));
      } else if (state.event != AuthChangeEvent.initialSession) {
        _pendingState = state;
      }
    });
    unawaited(_initializeBridge());
  }

  Future<void> _initializeBridge() async {
    await HteAuthRepository.initializeNativeSessionBridge();
    if (!mounted) return;
    _bridgeReady = true;
    final pending = _pendingState;
    if (pending != null) {
      unawaited(HteAuthRepository.syncAuthStateToNative(pending));
    }
  }

  @override
  void dispose() {
    final subscription = _subscription;
    if (subscription != null) unawaited(subscription.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
