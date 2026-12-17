import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/app_update.dart';

/// Finds newer builds: GitHub Releases for installed apps, and the deployed
/// `app-version.txt` for the web app (written at build time).
class UpdateRepository {
  UpdateRepository(
    this._http, {
    this.owner = 'repsi-technologies',
    this.repo = 'repsi-track',
  });

  final http.Client _http;
  final String owner;
  final String repo;

  /// Newest published release newer than [current], with the download for
  /// this platform ([assetSuffix]) or, if none, the release page.
  Future<AppUpdate?> latestRelease({
    required String current,
    String? assetSuffix,
  }) async {
    final res = await _http.get(
      Uri.https('api.github.com', '/repos/$owner/$repo/releases', {
        'per_page': '10',
      }),
      headers: const {'Accept': 'application/vnd.github+json'},
    );
    if (res.statusCode != 200) return null;
    final list = (jsonDecode(res.body) as List).cast<Map<String, dynamic>>();
    final release = list.where((r) => r['draft'] != true).firstOrNull;
    if (release == null) return null;
    final version = (release['tag_name'] as String).replaceFirst(
      RegExp('^v'),
      '',
    );
    if ((compareVersions(version, current) ?? 0) <= 0) return null;
    final assets = (release['assets'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    final asset = assetSuffix == null
        ? null
        : assets
              .where((a) => (a['name'] as String).endsWith(assetSuffix))
              .firstOrNull;
    final url =
        (asset?['browser_download_url'] ?? release['html_url']) as String;
    return AppUpdate(version: version, url: Uri.parse(url));
  }

  /// Web: the version string of the build currently deployed next to the app.
  Future<String?> deployedWebVersion(Uri page) async {
    final res = await _http.get(
      page
          .removeFragment()
          .resolve('app-version.txt')
          .replace(
            queryParameters: {'t': '${DateTime.now().millisecondsSinceEpoch}'},
          ),
    );
    final body = res.body.trim();
    if (res.statusCode != 200 || body.isEmpty || body.contains('<')) {
      return null;
    }
    return body;
  }
}
