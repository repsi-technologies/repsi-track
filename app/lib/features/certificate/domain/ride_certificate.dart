/// A ride the server has checked and frozen (ADR-038). Anyone with the code
/// can look it up; the numbers come from the server, not from this phone.
class RideCertificate {
  const RideCertificate({
    required this.id,
    required this.code,
    required this.issuedAt,
    required this.riderName,
    required this.startedAt,
    required this.endedAt,
    required this.distanceM,
    required this.movingTime,
    required this.points,
    required this.onTimePercent,
    required this.showRoute,
    this.title,
  });

  factory RideCertificate.fromJson(Map<String, dynamic> m) {
    final f = m['facts'] as Map<String, dynamic>;
    DateTime at(Object? s) => DateTime.parse(s as String).toUtc();
    return RideCertificate(
      id: m['id'] as String,
      code: m['code'] as String,
      issuedAt: at(m['issued_at']),
      riderName: m['rider_name'] as String,
      title: m['title'] as String?,
      showRoute: m['show_route'] as bool? ?? false,
      startedAt: at(f['started_at']),
      endedAt: at(f['ended_at']),
      distanceM: (f['distance_m'] as num).toDouble(),
      movingTime: Duration(seconds: (f['moving_s'] as num).toInt()),
      points: (f['points'] as num).toInt(),
      onTimePercent: (f['on_time_pct'] as num).toInt(),
    );
  }

  static const site = 'https://track.repsi.app/c/';

  final String id;

  /// 12 characters without look-alikes (no I, L, O, U).
  final String code;
  final DateTime issuedAt;
  final String riderName;
  final String? title;
  final DateTime startedAt;
  final DateTime endedAt;
  final double distanceM;
  final Duration movingTime;
  final int points;

  /// Share of the points the server had within 15 minutes of the moment they
  /// were recorded. That can't be made up afterwards.
  final int onTimePercent;
  final bool showRoute;

  /// Start to finish, nothing deducted.
  Duration get elapsed => endedAt.difference(startedAt);

  /// "7K3M-9QWX-2BTA", to read out or type over.
  String get prettyCode =>
      [for (var i = 0; i < code.length; i += 4) code.substring(i, i + 4)]
          .join('-');

  String get url => '$site#$code';
}

/// Why a certificate couldn't be made, in words for the rider.
class CertificateException implements Exception {
  const CertificateException(this.message);
  final String message;
  @override
  String toString() => message;
}

abstract interface class CertificateApi {
  Future<RideCertificate?> find(String rideId);

  /// [points]: how many this phone has, so a ride that is only half uploaded
  /// isn't certified. Null when the ride isn't on this phone.
  Future<RideCertificate> issue(
    String rideId, {
    required bool showRoute,
    String? title,
    int? points,
  });

  /// The code stops working at once.
  Future<void> withdraw(String id);
}
