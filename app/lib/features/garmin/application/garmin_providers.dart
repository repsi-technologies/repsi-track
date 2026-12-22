import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../data/garmin_api.dart';
import 'fit_import.dart';

final garminApiProvider = Provider<GarminApi?>((ref) {
  final c = ref.watch(supabaseClientProvider);
  return c == null || ref.watch(currentUserIdProvider) == null
      ? null
      : GarminApi(c);
});

final garminStatusProvider = FutureProvider<GarminStatus>((ref) async {
  final api = ref.watch(garminApiProvider);
  return api == null ? GarminStatus.unavailable : api.status();
});

/// Activities Garmin sent that aren't rides here yet.
final garminInboxProvider = FutureProvider<List<GarminInboxItem>>((ref) async {
  final status = await ref.watch(garminStatusProvider.future);
  final api = ref.watch(garminApiProvider);
  if (api == null || !status.connected) return const [];
  return api.inbox();
});

final garminControllerProvider = Provider<GarminController>(
  GarminController.new,
);

class GarminController {
  GarminController(this._ref);
  final Ref _ref;

  Future<Uri> authorizeUrl() => _ref.read(garminApiProvider)!.authorizeUrl();

  Future<void> disconnect() async {
    await _ref.read(garminApiProvider)?.disconnect();
    _ref.invalidate(garminStatusProvider);
  }

  /// Imports every waiting activity; returns how many became rides. One
  /// that is already here or has no track is set aside, not retried.
  Future<int> importInbox() async {
    final api = _ref.read(garminApiProvider);
    if (api == null) return 0;
    var n = 0;
    for (final item in await api.inbox()) {
      try {
        await _ref.read(fitImporterProvider).import(await api.download(item));
        await api.mark(item.id, 'imported');
        n++;
      } on FitImportException {
        await api.mark(item.id, 'skipped');
      }
    }
    _ref.invalidate(garminInboxProvider);
    return n;
  }
}
