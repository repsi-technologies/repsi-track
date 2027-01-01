import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:logging/logging.dart';

final _log = Logger('alerts');

enum RideAlert { longStop, crash, forecast, roadNote, signal }

/// Notifications the ride itself makes, for when the screen is off. They come
/// from the phone, not from a server.
abstract interface class RideAlerts {
  /// Call while the app is on screen: iPhones ask for permission here.
  Future<void> prepare();
  Future<void> show(RideAlert alert, String title, String body);
  Future<void> cancel(RideAlert alert);
}

class LocalRideAlerts implements RideAlerts {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<bool>? _ready;

  /// The website asks on screen instead; computers aren't on a bike.
  static bool get _phone =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<bool> _setUp() async {
    if (!_phone) return false;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_ride'),
        iOS: DarwinInitializationSettings(),
      ),
    );
    return true;
  }

  Future<void> _try(Future<void> Function() action) async {
    try {
      if (await (_ready ??= _setUp())) await action();
    } catch (e) {
      _log.info('alert: $e');
    }
  }

  @override
  Future<void> prepare() => _try(() async {});

  @override
  Future<void> show(RideAlert alert, String title, String body) => _try(
    () => _plugin.show(
      id: 100 + alert.index,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: switch (alert) {
          RideAlert.longStop => const AndroidNotificationDetails(
            'ride_checks',
            'Ride checks',
            channelDescription: 'Asks if all is OK after a long stop',
            importance: Importance.high,
            priority: Priority.high,
          ),
          RideAlert.crash => const AndroidNotificationDetails(
            'crash_check',
            'Crash check',
            channelDescription: 'Asks if you are OK after a hard knock',
            importance: Importance.max,
            priority: Priority.max,
            category: AndroidNotificationCategory.alarm,
            audioAttributesUsage: AudioAttributesUsage.alarm,
          ),
          RideAlert.forecast ||
          RideAlert.roadNote ||
          RideAlert.signal => const AndroidNotificationDetails(
            'ride_warnings',
            'Warnings on the way',
            channelDescription: 'Battery and daylight, notes on the road, and signals from your group',
            importance: Importance.high,
            priority: Priority.high,
          ),
        },
        iOS: const DarwinNotificationDetails(presentSound: true),
      ),
    ),
  );

  @override
  Future<void> cancel(RideAlert alert) =>
      _try(() => _plugin.cancel(id: 100 + alert.index));
}
