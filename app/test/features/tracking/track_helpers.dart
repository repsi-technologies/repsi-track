import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:repsi_track/features/tracking/data/location_access_service.dart';
import 'package:repsi_track/features/tracking/data/notification_access_service.dart';
import 'package:repsi_track/features/tracking/domain/location_access.dart';
import 'package:repsi_track/features/tracking/domain/location_provider.dart';
import 'package:repsi_track/features/tracking/domain/location_sample.dart';

const metresPerDegLat = 111195.0;

/// A fix [northM] metres north of a fixed origin in Bengaluru.
LocationSample fixAt(
  DateTime t, {
  double northM = 0,
  double accuracyM = 5,
  double? altitudeM,
  double? speedMps,
  bool mocked = false,
}) => LocationSample(
  lat: 12.97 + northM / metresPerDegLat,
  lng: 77.59,
  accuracyM: accuracyM,
  timestampUtc: t,
  source: LocationSource.phone,
  altitudeM: altitudeM,
  speedMps: speedMps,
  isMocked: mocked,
);

/// Location source driven by the test.
class FakeGps implements LocationProvider {
  ProviderReadiness readiness = ProviderReadiness.ready;
  StreamController<LocationSample>? _ctrl;
  int starts = 0;
  int stops = 0;

  bool get listening => _ctrl?.hasListener ?? false;

  void emit(LocationSample s) => _ctrl!.add(s);
  void fail(Object e) => _ctrl!.addError(e);

  @override
  LocationSource get source => LocationSource.phone;

  @override
  Future<ProviderReadiness> checkReadiness() async => readiness;

  @override
  Stream<LocationSample> start(TrackingProfile profile) {
    starts++;
    // A real onCancel, like geolocator's: without one, cancel() returns a
    // root-zone future that widget tests' fake clock never completes.
    _ctrl = StreamController<LocationSample>(onCancel: () async {});
    return _ctrl!.stream;
  }

  @override
  Future<void> stop() async => stops++;
}

/// The OS location prompt. [onRequest] plays the rider's answer.
class FakeLocationAccess implements LocationAccessService {
  @override
  Future<LocationSample> currentPosition(Duration timeLimit) =>
      Future.error('no fix');

  int requests = 0;
  int settingsOpened = 0;
  void Function()? onRequest;

  @override
  Future<LocationAccess> check() async => LocationAccess.granted;

  @override
  Future<LocationAccess> request() async {
    requests++;
    onRequest?.call();
    return LocationAccess.granted;
  }

  bool? isPrecise = true;

  @override
  Future<bool?> precise() async => isPrecise;

  @override
  Future<bool?> servicesEnabled() async => true;

  @override
  Future<bool> openSettings() async {
    settingsOpened++;
    return true;
  }
}

/// The Android 13+ notification permission.
class FakeNotificationAccess implements NotificationAccessService {
  LocationAccess status = LocationAccess.granted;
  LocationAccess answer = LocationAccess.granted;
  int requests = 0;

  @override
  TargetPlatform? get platform => TargetPlatform.android;

  @override
  bool get web => false;

  @override
  Future<LocationAccess> check() async => status;

  @override
  Future<LocationAccess> request() async {
    requests++;
    return status = answer;
  }

  @override
  Future<bool> openSettings() async => true;
}

extension MoveEast on LocationSample {
  LocationSample copyEast(double m) => LocationSample(
    lat: lat,
    lng: lng + m / (metresPerDegLat * 0.97448),
    accuracyM: accuracyM,
    timestampUtc: timestampUtc,
    source: source,
    speedMps: speedMps,
  );
}
