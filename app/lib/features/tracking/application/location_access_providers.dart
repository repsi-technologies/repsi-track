import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/location_access_service.dart';
import '../data/notification_access_service.dart';

final locationAccessServiceProvider = Provider<LocationAccessService>(
  (ref) => const LocationAccessService(),
);

final notificationAccessServiceProvider = Provider<NotificationAccessService>(
  (ref) => const NotificationAccessService(),
);
