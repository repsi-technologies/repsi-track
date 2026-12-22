import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import '../domain/location_sample.dart';
import 'browser_geolocation.dart';

BrowserGeolocation browserGeolocation() => const _WebGeolocation();

class _WebGeolocation implements BrowserGeolocation {
  const _WebGeolocation();

  web.Geolocation get _api => web.window.navigator.geolocation;

  @override
  bool get supported =>
      web.window.isSecureContext && web.window.navigator.has('geolocation');

  @override
  Future<BrowserPermission> permission() async {
    if (!web.window.navigator.has('permissions')) {
      return BrowserPermission.unknown;
    }
    try {
      final status = await web.window.navigator.permissions
          .query({'name': 'geolocation'}.jsify()! as JSObject)
          .toDart;
      return switch (status.state) {
        'granted' => BrowserPermission.granted,
        'denied' => BrowserPermission.denied,
        _ => BrowserPermission.prompt,
      };
    } catch (_) {
      return BrowserPermission.unknown;
    }
  }

  @override
  Future<LocationSample> current(Duration timeLimit) {
    final done = Completer<LocationSample>();
    _api.getCurrentPosition(
      (web.GeolocationPosition p) {
        if (!done.isCompleted) done.complete(_sample(p));
      }.toJS,
      (web.GeolocationPositionError e) {
        if (!done.isCompleted) done.completeError(_error(e));
      }.toJS,
      web.PositionOptions(
        enableHighAccuracy: true,
        timeout: timeLimit.inMilliseconds,
        maximumAge: 0,
      ),
    );
    return done.future;
  }

  @override
  Stream<LocationSample> watch() {
    int? id;
    late final StreamController<LocationSample> out;
    out = StreamController(
      onListen: () => id = _api.watchPosition(
        (web.GeolocationPosition p) {
          if (!out.isClosed) out.add(_sample(p));
        }.toJS,
        (web.GeolocationPositionError e) {
          if (!out.isClosed) out.addError(_error(e));
        }.toJS,
        web.PositionOptions(enableHighAccuracy: true, maximumAge: 0),
      ),
      onCancel: () {
        if (id != null) _api.clearWatch(id!);
      },
    );
    return out.stream;
  }

  static LocationSample _sample(web.GeolocationPosition p) => LocationSample(
    lat: p.coords.latitude,
    lng: p.coords.longitude,
    accuracyM: p.coords.accuracy,
    timestampUtc: DateTime.fromMillisecondsSinceEpoch(p.timestamp, isUtc: true),
    source: LocationSource.phone,
    altitudeM: p.coords.altitude,
    speedMps: _known(p.coords.speed),
    headingDeg: _known(p.coords.heading),
  );

  /// Browsers give null, NaN or -1 for "unknown".
  static double? _known(double? v) => v == null || v.isNaN || v < 0 ? null : v;

  static BrowserLocationException _error(web.GeolocationPositionError e) =>
      BrowserLocationException(switch (e.code) {
        1 => BrowserLocationError.denied,
        3 => BrowserLocationError.timeout,
        _ => BrowserLocationError.unavailable,
      });
}
