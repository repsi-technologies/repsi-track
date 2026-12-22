import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/di/providers.dart';
import '../../../core/utils/ids.dart';
import '../../tracking/application/tracking_providers.dart';
import '../data/evidence_store.dart';
import '../domain/log_entry.dart';

export '../data/evidence_store.dart' show EvidenceFormat;

final evidenceStoreProvider = Provider<EvidenceStore>(
  (ref) => EvidenceStore(ref.watch(appDatabaseProvider)),
);

final rideLogProvider = StreamProvider.autoDispose
    .family<List<LogEntry>, String>(
      (ref, rideId) => ref.watch(evidenceStoreProvider).watchLog(rideId),
    );

/// Opens the phone's share sheet with the file. Tests replace it.
final shareFileProvider =
    Provider<Future<void> Function(File file, String mimeType)>(
      (ref) =>
          (file, mimeType) => SharePlus.instance.share(
            ShareParams(files: [XFile(file.path, mimeType: mimeType)]),
          ),
    );

final exportDirProvider = Provider<Future<Directory> Function()>(
  (ref) => () async {
    final tmp = await getTemporaryDirectory();
    return Directory('${tmp.path}/evidence').create(recursive: true);
  },
);

final evidenceControllerProvider = Provider<EvidenceController>(
  EvidenceController.new,
);

class EvidenceController {
  EvidenceController(this._ref);
  final Ref _ref;

  /// Time, place and distance as they are right now. Taken when the rider
  /// taps, not after they finish typing. Null when no ride is going on.
  LogEntry? capture(LogKind kind) {
    final ride = _ref.read(rideRecorderProvider);
    if (!ride.active) return null;
    final now = _ref.read(clockProvider)();
    // Without a signal the last fix is where the rider was, not where they are.
    final fresh = ride.lastFix != null && ride.hasSignal(now);
    return LogEntry(
      id: newId(),
      kind: kind,
      at: now,
      distanceM: ride.distanceM,
      lat: fresh ? ride.lastFix!.lat : null,
      lng: fresh ? ride.lastFix!.lng : null,
      accuracyM: fresh ? ride.lastAccuracyM : null,
    );
  }

  Future<void> save(
    String rideId,
    LogEntry moment, {
    required LogKind kind,
    String place = '',
    String note = '',
    String witnessName = '',
    String witnessContact = '',
  }) => _ref
      .read(evidenceStoreProvider)
      .addEntry(
        rideId,
        LogEntry(
          id: moment.id,
          kind: kind,
          at: moment.at,
          distanceM: moment.distanceM,
          lat: moment.lat,
          lng: moment.lng,
          accuracyM: moment.accuracyM,
          place: place.trim(),
          note: note.trim(),
          witnessName: witnessName.trim(),
          witnessContact: witnessContact.trim(),
        ),
      );

  /// Makes the file and hands it to the share sheet. Works offline and while
  /// the ride is still recording.
  Future<void> export(String rideId, EvidenceFormat format) async {
    final now = _ref.read(clockProvider)();
    final store = _ref.read(evidenceStoreProvider);
    final evidence = await store.evidence(
      rideId,
      now: now,
      utcOffset: now.toLocal().timeZoneOffset,
    );
    if (evidence == null) {
      throw StateError('This ride was recorded on another phone.');
    }
    if (kIsWeb) {
      // A browser has no folders to write to: share it, or download it.
      final name = EvidenceStore.fileName(evidence, format);
      final text = EvidenceStore.pieces(evidence, format).join();
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              utf8.encode(text),
              name: name,
              mimeType: format.mimeType,
            ),
          ],
          fileNameOverrides: [name],
        ),
      );
      return;
    }
    final dir = await _ref.read(exportDirProvider)();
    final file = await store.write(evidence, format, dir);
    await _ref.read(shareFileProvider)(file, format.mimeType);
  }
}
