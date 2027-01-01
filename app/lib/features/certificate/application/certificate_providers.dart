import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../rides/application/rides_providers.dart';
import '../../sync/application/sync_controller.dart';
import '../../tracking/application/tracking_providers.dart';
import '../data/supabase_certificate_api.dart';
import '../domain/ride_certificate.dart';

/// Null without a backend.
final certificateApiProvider = Provider<CertificateApi?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return client == null ? null : SupabaseCertificateApi(client);
});

/// The certificate of a ride; null while it has none.
final certificateProvider = AsyncNotifierProvider.autoDispose
    .family<CertificateController, RideCertificate?, String>(
      CertificateController.new,
    );

class CertificateController extends AsyncNotifier<RideCertificate?> {
  CertificateController(this.rideId);
  final String rideId;

  @override
  Future<RideCertificate?> build() async =>
      ref.watch(certificateApiProvider)?.find(rideId);

  /// Throws [CertificateException] with words for the rider.
  Future<void> issue({required bool showRoute}) async {
    final api = ref.read(certificateApiProvider);
    if (api == null) {
      throw const CertificateException('Sign in to make a certificate.');
    }
    final store = ref.read(localRideStoreProvider);
    final onPhone = await store.has(rideId);
    final points = onPhone ? await store.pointCount(rideId) : null;
    final ride = await ref.read(rideByIdProvider(rideId).future);
    // The last points may still be waiting here.
    if (onPhone) {
      await ref.read(syncControllerProvider.notifier).syncNow(force: true);
    }
    final RideCertificate made;
    try {
      made = await api.issue(
        rideId,
        showRoute: showRoute,
        title: ride?.attempt ?? ride?.name,
        points: points,
      );
    } on CertificateException {
      rethrow;
    } catch (_) {
      throw const CertificateException(
        'No connection. A certificate is made by the server, so it needs internet.',
      );
    }
    if (ref.mounted) state = AsyncData(made);
  }

  Future<void> withdraw() async {
    final now = state.value;
    if (now == null) return;
    try {
      await ref.read(certificateApiProvider)!.withdraw(now.id);
    } catch (_) {
      throw const CertificateException(
        'No connection. The certificate still works.',
      );
    }
    if (ref.mounted) state = const AsyncData(null);
  }
}
