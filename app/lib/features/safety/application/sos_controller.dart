import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/di/providers.dart';
import '../../../core/models/geo_point.dart';
import '../../profile/application/profile_providers.dart';
import '../../sharing/application/share_controller.dart';
import '../../sharing/domain/live_share.dart';
import '../../tracking/application/location_access_providers.dart';
import '../../tracking/application/tracking_providers.dart';
import '../domain/sos_message.dart';
import 'contacts_providers.dart';

final _log = Logger('sos');

/// Opens a link outside the app; false when nothing can. Replaced in tests.
final openOutsideProvider = Provider<Future<bool> Function(Uri uri)>(
  (ref) =>
      (uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
);

final sosControllerProvider = Provider<SosController>(SosController.new);

/// Writes the SOS message and opens the phone's SMS app with it (ADR-032).
class SosController {
  SosController(this._ref);
  final Ref _ref;

  /// A place from the ride this recent needs no new look at the GPS.
  static const _fresh = Duration(minutes: 1);

  /// Someone is waiting for help: a message without a place beats a wait.
  static const _patience = Duration(seconds: 8);

  Future<String> message() async {
    final place = await _place();
    final name = _ref.read(myProfileProvider).value?.displayName;
    return sosText(
      name: name?.trim(),
      at: place?.at,
      accuracyM: place?.accuracyM,
      when: place?.when,
      liveUrl: await _liveUrl(),
    );
  }

  /// True when an SMS app opened. The rider still has to press send.
  Future<bool> openSms(String message) async {
    // Computers have no SMS app, and don't say so.
    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS) {
      return false;
    }
    try {
      final contacts = await _ref.read(contactsProvider.future);
      if (contacts.isEmpty) return false;
      return await _ref.read(openOutsideProvider)(
        smsUri(
          [for (final c in contacts) c.phoneE164],
          message,
          ios: defaultTargetPlatform == TargetPlatform.iOS,
        ),
      );
    } catch (e) {
      _log.warning('no SMS app: $e');
      return false;
    }
  }

  Future<({GeoPoint at, double? accuracyM, DateTime when})?> _place() async {
    final ride = _ref.read(rideRecorderProvider);
    final now = _ref.read(clockProvider)();
    final last = ride.lastFix == null
        ? null
        : (
            at: ride.lastFix!,
            accuracyM: ride.lastAccuracyM,
            when: ride.lastFixAt ?? ride.recoveredAt ?? now,
          );
    if (last != null &&
        ride.lastFixAt != null &&
        now.difference(last.when) < _fresh) {
      return last;
    }
    try {
      final p = await _ref
          .read(locationAccessServiceProvider)
          .currentPosition(_patience)
          .timeout(_patience);
      return (at: GeoPoint(p.lat, p.lng), accuracyM: p.accuracyM, when: now);
    } catch (e) {
      _log.info('no fresh place: $e');
      return last;
    }
  }

  /// During a ride the contacts can follow it. Uses the link that is on, or
  /// turns one on for 24 hours.
  Future<String?> _liveUrl() async {
    try {
      final sharing = _ref.read(shareControllerProvider);
      if (sharing.link != null) return sharing.link!.url;
      if (!sharing.canShare || !_ref.read(rideRecorderProvider).active) {
        return null;
      }
      final link = await _ref
          .read(shareControllerProvider.notifier)
          .start(const ShareOptions(length: ShareLength.oneDay));
      return link.url;
    } catch (e) {
      _log.warning('SOS without a live link: $e');
      return null;
    }
  }
}
