import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// How long a live link works.
enum ShareLength {
  ride('Until the ride ends', Duration(hours: 24)),
  oneHour('1 hour', Duration(hours: 1)),
  fourHours('4 hours', Duration(hours: 4)),
  oneDay('24 hours', Duration(hours: 24));

  const ShareLength(this.label, this.limit);
  final String label;

  /// Longest the link can work. For [ride] a safety stop, in case the ride is
  /// never finished.
  final Duration limit;
}

/// What people with the link see. Kept between rides.
class ShareOptions {
  const ShareOptions({
    this.length = ShareLength.ride,
    this.showName = true,
    this.showNumbers = true,
    this.showRoute = true,
    this.showArrival = true,
  });

  factory ShareOptions.fromJson(Map<String, dynamic> j) => ShareOptions(
    length:
        ShareLength.values.asNameMap()[j['length'] as String? ?? ''] ??
        ShareLength.ride,
    showName: j['name'] as bool? ?? true,
    showNumbers: j['numbers'] as bool? ?? true,
    showRoute: j['route'] as bool? ?? true,
    showArrival: j['arrival'] as bool? ?? true,
  );

  final ShareLength length;

  /// First name only.
  final bool showName;

  /// Speed, distance and time.
  final bool showNumbers;

  /// The line ridden so far; without it, only where the rider is now.
  final bool showRoute;

  /// When the rider arrives and how full the phone's battery is (ADR-039).
  final bool showArrival;

  Map<String, Object?> toJson() => {
    'length': length.name,
    'name': showName,
    'numbers': showNumbers,
    'route': showRoute,
    'arrival': showArrival,
  };

  ShareOptions copyWith({
    ShareLength? length,
    bool? showName,
    bool? showNumbers,
    bool? showRoute,
    bool? showArrival,
  }) => ShareOptions(
    length: length ?? this.length,
    showName: showName ?? this.showName,
    showNumbers: showNumbers ?? this.showNumbers,
    showRoute: showRoute ?? this.showRoute,
    showArrival: showArrival ?? this.showArrival,
  );
}

/// One live link (ADR-019). The phone makes it up itself, so it can be sent
/// at once, even offline; the server is told as soon as it can be reached.
class LiveShare {
  const LiveShare({
    required this.id,
    required this.token,
    required this.options,
    required this.createdAt,
    required this.expiresAt,
    this.rideId,
    this.synced = false,
  });

  static const site = 'https://track.repsi.app/live/';

  final String id;

  /// The secret in the link. The server only ever gets its SHA-256.
  final String token;
  final ShareOptions options;
  final DateTime createdAt;
  final DateTime expiresAt;

  /// The ride it follows; null until one starts.
  final String? rideId;

  /// The server knows the link as it is now.
  final bool synced;

  /// The secret sits after '#', which browsers never send to a web server.
  String get url => '$site#$token';
  String get tokenHash => sha256.convert(ascii.encode(token)).toString();

  /// 256 random bits as 43 URL-safe characters.
  static String newToken([Random? random]) {
    final r = random ?? Random.secure();
    return base64Url
        .encode([for (var i = 0; i < 32; i++) r.nextInt(256)])
        .replaceAll('=', '');
  }

  LiveShare copyWith({ShareOptions? options, String? rideId, bool? synced}) =>
      LiveShare(
        id: id,
        token: token,
        options: options ?? this.options,
        createdAt: createdAt,
        expiresAt: expiresAt,
        rideId: rideId ?? this.rideId,
        synced: synced ?? this.synced,
      );
}

/// Tells the server about links. Every call may safely be repeated.
abstract interface class ShareApi {
  /// Creates the link, or updates what it shows and the ride it follows.
  /// Throws [RideNotUploaded] when the server hasn't seen the ride yet.
  Future<void> save(LiveShare share, {required int minutes});

  Future<void> stop(String id);
}

class RideNotUploaded implements Exception {
  const RideNotUploaded();
  @override
  String toString() => 'The ride is not on the server yet';
}
