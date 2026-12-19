import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:logging/logging.dart';

final _log = Logger('google-sheet');

/// What happened when Google's account sheet was asked for an account.
sealed class SheetResult {
  const SheetResult();
}

/// The rider picked an account. [rawNonce] goes to Supabase, which checks it
/// against the hash inside [idToken].
class SheetAccount extends SheetResult {
  const SheetAccount({required this.idToken, required this.rawNonce});
  final String idToken;
  final String rawNonce;
}

/// The rider closed the sheet: do nothing more.
class SheetDismissed extends SheetResult {
  const SheetDismissed();
}

/// This phone can't show the sheet: no Google Play services, no Google
/// account, or a build Google doesn't know. The browser still works.
class SheetUnavailable extends SheetResult {
  const SheetUnavailable();
}

/// Google's own "Choose an account" sheet on Android (ADR-020). It opens over
/// the app, so the rider never sees a browser or a server address.
class GoogleAccountSheet {
  GoogleAccountSheet(this._serverClientId);

  /// The public web client ID that Supabase accepts Google tokens for.
  final String _serverClientId;

  // Google's plugin may be set up only once per run, nonce included.
  static Future<String>? _setUp;

  Future<String> _initialise() async {
    final random = Random.secure();
    final raw = base64UrlEncode(List.generate(32, (_) => random.nextInt(256)))
        .replaceAll('=', '');
    await GoogleSignIn.instance.initialize(
      serverClientId: _serverClientId,
      nonce: sha256.convert(utf8.encode(raw)).toString(),
    );
    return raw;
  }

  Future<SheetResult> pick() async {
    try {
      final raw = await (_setUp ??= _initialise());
      final account = await GoogleSignIn.instance.authenticate();
      final token = account.authentication.idToken;
      if (token == null) return const SheetUnavailable();
      return SheetAccount(idToken: token, rawNonce: raw);
    } on GoogleSignInException catch (e) {
      _log.info('account sheet: ${e.code.name} ${e.description ?? ''}');
      return resultFor(e);
    } catch (e) {
      _log.warning('account sheet failed: $e');
      _setUp = null;
      return const SheetUnavailable();
    }
  }

  /// Google reports a build it doesn't recognise as "canceled" with a [16]
  /// in front, straight after an account is tapped. That isn't the rider
  /// changing their mind, so it must lead to the browser.
  static SheetResult resultFor(GoogleSignInException e) {
    final refused = (e.description ?? '').contains('[16]');
    return e.code == GoogleSignInExceptionCode.canceled && !refused
        ? const SheetDismissed()
        : const SheetUnavailable();
  }

  /// Lets the next rider on this phone choose a different account.
  Future<void> forget() async {
    if (_setUp == null) return;
    try {
      await _setUp;
      await GoogleSignIn.instance.signOut();
    } catch (e) {
      _log.info('could not clear the Google account: $e');
    }
  }
}
