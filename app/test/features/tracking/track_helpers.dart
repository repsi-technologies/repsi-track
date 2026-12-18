import 'dart:async';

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
