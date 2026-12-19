/// Build-time configuration, supplied with
/// `flutter run --dart-define-from-file=env/dev.json` (or the VS Code
/// launch config, which passes it for you).
///
/// Only the public publishable Supabase key belongs here. The
/// service-role key must never be shipped in the app.
enum Flavor { dev, prod }

abstract final class Env {
  static const String _flavor = String.fromEnvironment(
    'FLAVOR',
    defaultValue: 'dev',
  );

  // Dev fallbacks for the "Track" project so a plain `flutter run` works.
  // Both values are public client credentials by design (they ship inside
  // every app build); data is protected by RLS, not by hiding them.
  // Prod builds never use these — they must pass values explicitly.
  static const _devUrl = 'https://youvcfemqxqogycixded.supabase.co';
  static const _devPublishableKey =
      'sb_publishable_7125gSmYtfNeuBxzinWvqg_lTRZ5rno';

  static const String _url = String.fromEnvironment('SUPABASE_URL');
  static const String _key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  /// Set by release builds (tools/release/write_env.sh); "dev" locally.
  static const String appVersion = String.fromEnvironment(
    'APP_VERSION',
    defaultValue: 'dev',
  );

  /// Where this build came from: "github" (release downloads, may self-check
  /// for updates), "web", or empty for local runs. Store builds must not
  /// self-update (Play policy), so they leave this unset.
  static const String distribution = String.fromEnvironment('DISTRIBUTION');

  /// Google's public web client ID. Supabase accepts Google tokens issued for
  /// it, so the Android account sheet asks for one (ADR-020). Not a secret:
  /// it is in every Google sign-in address.
  static const String googleServerClientId =
      '767151061908-n16tspcp52ahbv1bstm2k1apqdts8nv1.apps.googleusercontent.com';

  /// CARTO basemaps key (ADR-009). A public client key like the publishable
  /// one: it ships in every build, so restrict it to our app and domains in
  /// the CARTO dashboard. Without it the map uses OpenStreetMap's
  /// own tiles, which are for light use only. Release builds drop a key that
  /// CARTO doesn't accept (tools/release/write_env.sh).
  static const String mapTilesKey = String.fromEnvironment('MAP_TILES_KEY');

  static Flavor get flavor => _flavor == 'prod' ? Flavor.prod : Flavor.dev;
  static bool get isDev => flavor == Flavor.dev;

  static String get supabaseUrl => _url.isNotEmpty
      ? _url
      : isDev
      ? _devUrl
      : '';

  static String get supabasePublishableKey => _key.isNotEmpty
      ? _key
      : isDev
      ? _devPublishableKey
      : '';

  /// False when a prod build was started without its env file.
  static bool get isBackendConfigured =>
      supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;
}
