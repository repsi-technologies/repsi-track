import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/browser_geolocation.dart';
import '../data/browser_location.dart';
import '../data/location_access_service.dart';
import '../data/notification_access_service.dart';

/// Web only.
final browserGeolocationProvider = Provider<BrowserGeolocation>(
  (ref) => browserGeolocation(),
);

/// Web only.
final browserLocationAccessProvider = Provider<BrowserLocationAccess>(
  (ref) => BrowserLocationAccess(ref.watch(browserGeolocationProvider)),
);

final locationAccessServiceProvider = Provider<LocationAccessService>(
  (ref) => kIsWeb
      ? ref.watch(browserLocationAccessProvider)
      : const LocationAccessService(),
);

final notificationAccessServiceProvider = Provider<NotificationAccessService>(
  (ref) => const NotificationAccessService(),
);
