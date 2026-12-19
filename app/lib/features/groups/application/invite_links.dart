import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';

import '../domain/group_models.dart';

final _log = Logger('invite');

/// Links that opened the app, the one that started it included. Empty in the
/// browser, where the invite page itself answers.
final openedLinksProvider = Provider<Stream<Uri>>(
  (ref) => kIsWeb ? const Stream.empty() : AppLinks().uriLinkStream,
);

/// Code of an invite the rider opened but hasn't seen the join screen for,
/// kept while they sign in first.
final pendingInviteProvider = NotifierProvider<PendingInvite, String?>(
  PendingInvite.new,
);

class PendingInvite extends Notifier<String?> {
  @override
  String? build() {
    final sub = ref.watch(openedLinksProvider).listen((link) {
      final code = inviteCodeFrom(link);
      if (code != null) state = code;
    }, onError: (Object e) => _log.info('link not read: $e'));
    ref.onDispose(sub.cancel);
    return null;
  }

  String? take() {
    final code = state;
    if (code != null) state = null;
    return code;
  }
}
