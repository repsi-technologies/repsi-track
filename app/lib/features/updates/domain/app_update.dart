/// A newer build the rider can move to.
class AppUpdate {
  const AppUpdate({
    required this.version,
    required this.url,
    this.reload = false,
  });

  /// Version name without the leading "v", e.g. `0.1.4`.
  final String version;

  /// Download (installed apps) or page to reload (web).
  final Uri url;

  /// Web: the new version is already live — reloading the page installs it.
  final bool reload;
}

/// Compares dotted numeric versions: `0.1.10` > `0.1.9`. Returns null when
/// either side isn't a plain version (e.g. "dev" builds), so they never
/// prompt for updates.
int? compareVersions(String a, String b) {
  List<int>? parse(String v) {
    final parts = v.trim().replaceFirst(RegExp('^v'), '').split('.');
    final out = <int>[];
    for (final p in parts) {
      final n = int.tryParse(p);
      if (n == null) return null;
      out.add(n);
    }
    return out.isEmpty ? null : out;
  }

  final x = parse(a), y = parse(b);
  if (x == null || y == null) return null;
  for (var i = 0; i < x.length || i < y.length; i++) {
    final d = (i < x.length ? x[i] : 0) - (i < y.length ? y[i] : 0);
    if (d != 0) return d.sign;
  }
  return 0;
}
