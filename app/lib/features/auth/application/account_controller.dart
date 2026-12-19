import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';

import '../../../core/di/providers.dart';
import 'auth_providers.dart';

final _log = Logger('account');

/// Deletes the signed-in rider for good: first on the server, then everything
/// of theirs on this phone. If the server can't be reached nothing is touched
/// and this throws, so a rider never loses rides to a half-done deletion.
class AccountController {
  const AccountController(this._ref);
  final Ref _ref;

  Future<void> deleteAccount() async {
    final auth = _ref.read(authRepositoryProvider)!;
    final uid = auth.currentUserId!;
    await auth.deleteAccount();
    if (!kIsWeb) {
      try {
        await _ref.read(appDatabaseProvider).deleteAllOf(uid);
      } catch (e) {
        _log.warning('Account deleted, but not the copy on this phone: $e');
      }
    }
    await auth.forgetSession();
  }
}

final accountControllerProvider = Provider<AccountController>(
  AccountController.new,
);
