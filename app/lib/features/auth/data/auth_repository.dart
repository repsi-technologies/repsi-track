import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/links.dart';
import 'google_account_sheet.dart';

/// How far "Continue with Google" got.
enum GoogleStep {
  /// Signed in without leaving the app.
  signedIn,

  /// Google is open in the browser; the session arrives with the return link.
  inBrowser,

  /// The rider closed Google's account sheet.
  dismissed,
}

/// Email one-time-code and Google sign-in (ADR-007, ADR-020).
class AuthRepository {
  /// [_url] and [_key] are the Supabase URL and publishable key. [_sheet] is
  /// Google's account sheet, where the platform has one.
  AuthRepository(this._client, this._url, this._key, [this._sheet]);
  final SupabaseClient _client;
  final String _url;
  final String _key;
  final GoogleAccountSheet? _sheet;

  /// Mobile apps return from the browser through this deep link
  /// (AndroidManifest intent-filter / iOS CFBundleURLTypes).
  static const oauthRedirect = 'app.repsi.track://login-callback';

  /// Google sign-in works on web, Android and iOS. Desktop builds use the
  /// email code (no reliable OAuth return path for a desktop app yet).
  static bool get googleSupportedOnThisPlatform =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  /// Whether the Google provider is switched on in Supabase Auth.
  /// Reads the public `/auth/v1/settings` endpoint.
  Future<bool> isGoogleEnabled() async {
    final res = await http
        .get(Uri.parse('$_url/auth/v1/settings'), headers: {'apikey': _key})
        .timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) return false;
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return (body['external'] as Map<String, dynamic>?)?['google'] == true;
  }

  /// Android shows Google's account sheet over the app. Where it can't be
  /// shown, and on every other platform, Google opens in the browser.
  Future<GoogleStep> signInWithGoogle() async {
    switch (await _sheet?.pick()) {
      case SheetAccount(:final idToken, :final rawNonce):
        await _client.auth.signInWithIdToken(
          provider: OAuthProvider.google,
          idToken: idToken,
          nonce: rawNonce,
        );
        return GoogleStep.signedIn;
      case SheetDismissed():
        return GoogleStep.dismissed;
      case SheetUnavailable() || null:
        await _signInInBrowser();
        return GoogleStep.inBrowser;
    }
  }

  /// Opens Google in the browser; the session arrives via [authChanges].
  Future<void> _signInInBrowser() async {
    await _client.auth.signInWithOAuth(
      OAuthProvider.google,
      // Trailing slash so the origin matches the `https://host/**` entries
      // in the Supabase redirect allow list (else it falls back to site_url).
      redirectTo: kIsWeb ? '${Uri.base.origin}/' : oauthRedirect,
      authScreenLaunchMode: kIsWeb
          ? LaunchMode.platformDefault
          : LaunchMode.externalApplication,
    );
  }

  Session? get currentSession => _client.auth.currentSession;
  String? get currentUserId => _client.auth.currentUser?.id;
  String? get currentEmail => _client.auth.currentUser?.email;

  /// Session changes. A failed background token refresh (offline, flaky
  /// network) arrives as a stream error; the session is kept and refreshed
  /// again automatically, so it is logged rather than surfaced.
  Stream<AuthState> authChanges() =>
      quietRefreshErrors(_client.auth.onAuthStateChange);

  /// Sends a 6-digit code. [createUser] is true for sign-up, false for login,
  /// so a typo on the login screen doesn't silently create a new account.
  Future<void> sendCode({
    required String email,
    required bool createUser,
    String? displayName,
  }) {
    return _client.auth.signInWithOtp(
      email: email.trim().toLowerCase(),
      shouldCreateUser: createUser,
      data: displayName == null ? null : {'display_name': displayName.trim()},
    );
  }

  /// Only for [Links.reviewAccount]; riders have no password.
  Future<void> signInWithPassword(String email, String password) =>
      _client.auth.signInWithPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );

  Future<void> verifyCode({required String email, required String code}) async {
    await _client.auth.verifyOTP(
      email: email.trim().toLowerCase(),
      token: code.trim(),
      type: OtpType.email,
    );
  }

  /// Deletes the account and everything that belongs to it on the server.
  Future<void> deleteAccount() => _client.rpc<void>('delete_my_account');

  /// Ends the session on this phone only. The server's answer doesn't matter:
  /// after [deleteAccount] it no longer knows the rider.
  Future<void> forgetSession() async {
    try {
      await _sheet?.forget();
      await _client.auth.signOut(scope: SignOutScope.local);
    } catch (e) {
      _log.info('Sign-out after deleting the account: $e');
    }
  }

  Future<void> signOut() async {
    await _sheet?.forget();
    await _client.auth.signOut();
  }
}

/// Turns Supabase auth errors into short, user-facing sentences.
String describeAuthError(Object e) {
  if (e is AuthException) {
    final m = e.message.toLowerCase();
    // Per-email resend interval: "...you can only request this after 52 seconds."
    final wait = RegExp(r'after (\d+) seconds?').firstMatch(m);
    if (wait != null) {
      final s = int.parse(wait.group(1)!);
      return 'Please wait $s second${s == 1 ? '' : 's'} before requesting another code.';
    }
    // Project-wide email quota (e.g. emails per hour).
    if (m.contains('email rate limit') ||
        e.code == 'over_email_send_rate_limit') {
      return 'Too many codes have been sent recently. Please try again in a few minutes.';
    }
    if (e.statusCode == '429' || m.contains('rate limit')) {
      return 'Too many attempts. Please wait a minute and try again.';
    }
    if (m.contains('error sending')) {
      return "We couldn't send the email just now. Please try again in a minute.";
    }
    if (m.contains('signups not allowed') || m.contains('user not found')) {
      return 'No account found for this email. Create one instead.';
    }
    if (e.code == 'invalid_credentials') return 'Wrong email or password.';
    if (m.contains('expired') || m.contains('invalid')) {
      return 'That code is wrong or has expired. Request a new one.';
    }
    // Never show raw server JSON to riders.
    final raw = e.message.trim();
    if (raw.startsWith('{') || raw.isEmpty) {
      return 'Something went wrong on our side. Please try again.';
    }
    return raw;
  }
  return 'Could not reach REPSI. Check your connection and try again.';
}

final _log = Logger('auth');

/// Drops network failures of the background token refresh from [changes]
/// (logged instead); other auth errors still reach listeners.
Stream<T> quietRefreshErrors<T>(Stream<T> changes) => changes.handleError(
  (Object e) => _log.info('Session refresh failed, will retry: $e'),
  test: (e) => e is AuthRetryableFetchException,
);
