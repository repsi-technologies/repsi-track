import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/features/tracking/data/browser_geolocation.dart';
import 'package:repsi_track/features/tracking/data/browser_location.dart';
import 'package:repsi_track/features/tracking/domain/location_access.dart';
import 'package:repsi_track/features/tracking/domain/location_provider.dart';
import 'package:repsi_track/features/tracking/domain/location_sample.dart';
import 'package:repsi_track/features/tracking/presentation/browser_location_help.dart';

class _Browser implements BrowserGeolocation {
  @override
  bool supported = true;
  BrowserPermission says = BrowserPermission.prompt;
  BrowserLocationError? error;
  final fixes = StreamController<LocationSample>();

  @override
  Future<BrowserPermission> permission() async => says;

  @override
  Future<LocationSample> current(Duration timeLimit) async =>
      error == null ? _fix : throw BrowserLocationException(error!);

  @override
  Stream<LocationSample> watch() => fixes.stream;
}

final _fix = LocationSample(
  lat: 12.97,
  lng: 77.59,
  accuracyM: 6,
  timestampUtc: DateTime.utc(2026, 12, 22),
  source: LocationSource.phone,
);

void main() {
  late _Browser browser;
  late BrowserLocationAccess access;
  late BrowserLocationProvider gps;

  setUp(() {
    browser = _Browser();
    access = BrowserLocationAccess(browser);
    gps = BrowserLocationProvider(browser, access);
  });

  test(
    'Safari keeps saying "prompt" after Allow: the ride can start',
    () async {
      expect(await gps.checkReadiness(), ProviderReadiness.permissionDenied);
      expect(await access.request(), LocationAccess.granted);
      expect(await access.check(), LocationAccess.granted);
      expect(await gps.checkReadiness(), ProviderReadiness.ready);
    },
  );

  test('a slow first fix is not a refusal', () async {
    browser.error = BrowserLocationError.timeout;
    expect(await access.request(), LocationAccess.granted);
    browser.error = BrowserLocationError.unavailable;
    expect(await access.request(), LocationAccess.granted);
  });

  test("Don't Allow blocks, until the browser allows it again", () async {
    browser.error = BrowserLocationError.denied;
    expect(await access.request(), LocationAccess.blocked);
    expect(
      await gps.checkReadiness(),
      ProviderReadiness.permissionDeniedForever,
    );
    browser.says = BrowserPermission.granted;
    expect(await gps.checkReadiness(), ProviderReadiness.ready);
  });

  test('no location API, or no https: not available', () async {
    browser.supported = false;
    expect(await access.request(), LocationAccess.unsupported);
    expect(await gps.checkReadiness(), ProviderReadiness.deviceUnavailable);
  });

  test('a lost signal does not end the recording, a refusal does', () async {
    final got = <LocationSample>[];
    final errors = <Object>[];
    final sub = gps
        .start(TrackingProfile.moving)
        .listen(got.add, onError: errors.add);
    browser.fixes
      ..add(_fix)
      ..addError(
        const BrowserLocationException(BrowserLocationError.unavailable),
      )
      ..addError(const BrowserLocationException(BrowserLocationError.timeout))
      ..add(_fix);
    await pumpEventQueue();
    expect(got, hasLength(2));
    expect(errors, isEmpty);

    browser.fixes.addError(
      const BrowserLocationException(BrowserLocationError.denied),
    );
    await pumpEventQueue();
    // The recorder reads "permission" and says so.
    expect('${errors.single}', contains('permission'));
    expect(await access.check(), LocationAccess.blocked);
    await sub.cancel();
  });

  test('the way to allow location fits the phone', () {
    expect(
      browserLocationHelp(platform: TargetPlatform.iOS),
      contains('Safari Websites'),
    );
    expect(
      browserLocationHelp(platform: TargetPlatform.windows),
      contains('address bar'),
    );
  });
}
