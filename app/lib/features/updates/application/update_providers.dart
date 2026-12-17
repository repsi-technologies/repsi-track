import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';

import '../../../core/config/env.dart';
import '../data/update_repository.dart';
import '../domain/app_update.dart';

final _log = Logger('updates');

final updateRepositoryProvider = Provider<UpdateRepository>(
  (ref) => UpdateRepository(http.Client()),
);

/// Release file for this platform (see .github/workflows/release.yml).
String? releaseAssetSuffix(TargetPlatform p) => switch (p) {
  TargetPlatform.android => '-android.apk',
  TargetPlatform.windows => '-windows-setup.exe',
  TargetPlatform.macOS => '-macos-unsigned.zip',
  TargetPlatform.linux => '-linux-x64.tar.gz',
  _ => null, // iOS: open the release page.
};

/// A newer version, or null. Re-checks every 30 minutes while watched.
/// Only builds published through GitHub/web check — store builds (Play,
/// App Store) must use the store's own update flow.
final appUpdateProvider = FutureProvider<AppUpdate?>((ref) async {
  final timer = Timer(const Duration(minutes: 30), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  if (Env.appVersion == 'dev') return null;
  final repo = ref.read(updateRepositoryProvider);
  try {
    if (kIsWeb) {
      final live = await repo.deployedWebVersion(Uri.base);
      if (live == null || live == Env.appVersion) return null;
      return AppUpdate(
        version: live,
        url: Uri.base.replace(queryParameters: {'v': live}),
        reload: true,
      );
    }
    if (Env.distribution != 'github') return null;
    return await repo.latestRelease(
      current: Env.appVersion,
      assetSuffix: releaseAssetSuffix(defaultTargetPlatform),
    );
  } catch (e) {
    _log.fine('Update check skipped: $e');
    return null;
  }
});
