import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/features/tracking/data/notification_access_service.dart';
import 'package:repsi_track/features/tracking/domain/location_access.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('only Android phones have a ride-notification permission', () async {
    const ios = NotificationAccessService(platform: TargetPlatform.iOS);
    const web = NotificationAccessService(
      platform: TargetPlatform.android,
      web: true,
    );
    expect(await ios.check(), LocationAccess.unsupported);
    expect(await ios.request(), LocationAccess.unsupported);
    expect(await web.check(), LocationAccess.unsupported);
  });

  test('a missing plugin never blocks a ride', () async {
    const android = NotificationAccessService(platform: TargetPlatform.android);
    expect(await android.check(), LocationAccess.unsupported);
  });
}
