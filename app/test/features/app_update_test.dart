import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:repsi_track/features/updates/application/update_providers.dart';
import 'package:repsi_track/features/updates/data/update_repository.dart';
import 'package:repsi_track/features/updates/domain/app_update.dart';

Map<String, dynamic> _release(String tag, {bool draft = false}) => {
  'tag_name': tag,
  'draft': draft,
  'html_url': 'https://github.com/x/y/releases/tag/$tag',
  'assets': [
    for (final s in ['android.apk', 'windows-setup.exe', 'linux-x64.tar.gz'])
      {
        'name': 'repsi-track-$tag-$s',
        'browser_download_url': 'https://dl.example/repsi-track-$tag-$s',
      },
  ],
};

UpdateRepository _repo(List<Map<String, dynamic>> releases, {int code = 200}) =>
    UpdateRepository(
      MockClient((_) async => http.Response(jsonEncode(releases), code)),
    );

void main() {
  group('compareVersions', () {
    test('numeric, not lexical', () {
      expect(compareVersions('0.1.10', '0.1.9'), 1);
      expect(compareVersions('v0.1.3', '0.1.3'), 0);
      expect(compareVersions('0.1.2', '0.2.0'), -1);
      expect(compareVersions('1.0', '1.0.0'), 0);
    });
    test('non-versions never compare', () {
      expect(compareVersions('dev', '0.1.3'), isNull);
      expect(compareVersions('0.1.3', 'web-abc1234'), isNull);
    });
  });

  group('latestRelease', () {
    test('newer release returns this platform\'s download', () async {
      final u = await _repo([_release('v0.1.4'), _release('v0.1.3')])
          .latestRelease(current: '0.1.3', assetSuffix: '-android.apk');
      expect(u?.version, '0.1.4');
      expect(u?.url.toString(), endsWith('v0.1.4-android.apk'));
      expect(u?.reload, isFalse);
    });

    test('same version → no update', () async {
      final u = await _repo([_release('v0.1.3')])
          .latestRelease(current: '0.1.3', assetSuffix: '-android.apk');
      expect(u, isNull);
    });

    test('drafts are ignored', () async {
      final u = await _repo([
        _release('v0.2.0', draft: true),
        _release('v0.1.3'),
      ]).latestRelease(current: '0.1.3');
      expect(u, isNull);
    });

    test('no matching file → release page', () async {
      final u = await _repo([_release('v0.1.4')])
          .latestRelease(current: '0.1.3', assetSuffix: null);
      expect(u?.url.toString(), contains('/releases/tag/v0.1.4'));
    });

    test('API error → no update', () async {
      final u = await _repo(
        const [],
        code: 403,
      ).latestRelease(current: '0.1.3');
      expect(u, isNull);
    });
  });

  test('only released platforms have a download', () {
    expect(releaseAssetSuffix(TargetPlatform.android), '-android.apk');
    expect(releaseAssetSuffix(TargetPlatform.windows), '-windows-setup.exe');
    expect(releaseAssetSuffix(TargetPlatform.linux), '-linux-x64.tar.gz');
    expect(releaseAssetSuffix(TargetPlatform.iOS), isNull);
    expect(releaseAssetSuffix(TargetPlatform.macOS), isNull);
  });

  test('web version file: HTML fallbacks are ignored', () async {
    final repo = UpdateRepository(
      MockClient((_) async => http.Response('<!doctype html>', 200)),
    );
    expect(
      await repo.deployedWebVersion(
        Uri.parse('https://track.repsi.app/#/home'),
      ),
      isNull,
    );
    final ok = UpdateRepository(
      MockClient((req) async {
        expect(req.url.path, '/app-version.txt');
        return http.Response('web-abc1234\n', 200);
      }),
    );
    expect(
      await ok.deployedWebVersion(Uri.parse('https://track.repsi.app/#/home')),
      'web-abc1234',
    );
  });
}
