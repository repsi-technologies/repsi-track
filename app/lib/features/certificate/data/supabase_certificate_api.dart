import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/ride_certificate.dart';

/// [CertificateApi] over `issue_certificate` and the rider's own rows of
/// `ride_certificates` (docs/06).
class SupabaseCertificateApi implements CertificateApi {
  SupabaseCertificateApi(this._client);
  final SupabaseClient _client;

  static const _timeout = Duration(seconds: 30);
  static const _columns =
      'id, code, issued_at, rider_name, title, facts, show_route';

  @override
  Future<RideCertificate?> find(String rideId) async {
    final row = await _client
        .from('ride_certificates')
        .select(_columns)
        .eq('ride_id', rideId)
        .maybeSingle()
        .timeout(_timeout);
    return row == null ? null : RideCertificate.fromJson(row);
  }

  @override
  Future<RideCertificate> issue(
    String rideId, {
    required bool showRoute,
    String? title,
    int? points,
  }) async {
    try {
      final res = await _client
          .rpc<dynamic>(
            'issue_certificate',
            params: {
              'p_ride_id': rideId,
              'p_show_route': showRoute,
              'p_title': title,
              'p_points': points,
            },
          )
          .timeout(_timeout);
      return RideCertificate.fromJson(res as Map<String, dynamic>);
    } on PostgrestException catch (e) {
      throw CertificateException(describe(e.message, e.code));
    }
  }

  static String describe(String message, String? code) => switch (message) {
    final m when m.contains('ride_not_uploaded') => 'This ride hasn\'t uploaded completely yet. Try again in a minute, with internet.',
    final m when m.contains('ride_imported') => 'This ride came from a file. Only rides recorded with REPSI TRACK can be certified.',
    final m when m.contains('ride_too_short') =>
      'Only rides of 1 km or more can be certified.',
    final m when m.contains('rate_limited') =>
      'That was quick. Wait a minute and try again.',
    _ when code == 'PGRST202' =>
      'Certificates aren\'t switched on yet. Try again later.',
    _ => 'The certificate couldn\'t be made. Try again later.',
  };

  @override
  Future<void> withdraw(String id) =>
      _client.from('ride_certificates').delete().eq('id', id).timeout(_timeout);
}
