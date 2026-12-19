/// Public pages and contact (app/web/). Also given to Google Play, so keep
/// the addresses when the pages change.
abstract final class Links {
  static const site = 'https://track.repsi.app';
  static const privacy = '$site/privacy/';
  static const terms = '$site/terms/';
  static const support = 'support@repsi.app';

  /// The one account that signs in with a password instead of an emailed code.
  /// Google's and Apple's reviewers can't read our email, and Play demands a
  /// login that skips one-time codes. The password is set in the Supabase
  /// dashboard and given only to the stores (docs/09-play-store.md).
  static const reviewAccount = 'playreview@repsi.app';
}
