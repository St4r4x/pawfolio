/// What can be changed when building the app, with `--dart-define`.
class AppConfig {
  /// Google Play requires the policy to be reachable from the app. The link is
  /// hidden as long as there is no page to open.
  static const privacyPolicyUrl = String.fromEnvironment('PRIVACY_POLICY_URL');

  /// The GitHub repository, as "owner/name", whose releases are the app's new
  /// versions. To be left empty for Google Play, which forbids an app to offer
  /// updates of its own.
  static const updatesRepo = String.fromEnvironment('UPDATES_REPO');

  /// What lets Google recognize the app: the id of the "Web application" client,
  /// not of the Android one. Not a secret. Signing in with Google is not offered
  /// without it, see docs/publication/connexion-google.md.
  static const googleClientId = String.fromEnvironment('GOOGLE_CLIENT_ID');

  /// OpenStreetMap's own server suits a small audience only: its usage policy
  /// (https://operations.osmfoundation.org/policies/tiles/) promises nothing,
  /// and lets it block an app that weighs too much.
  static const mapTilesUrl = String.fromEnvironment(
    'MAP_TILES_URL',
    defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  );

  /// Whom to credit for the map. Another server's tiles are often drawn from
  /// OpenStreetMap too, and then credit both.
  static const mapCredit = String.fromEnvironment(
    'MAP_CREDIT',
    defaultValue: '© OpenStreetMap',
  );
  static const mapCreditUrl = 'https://www.openstreetmap.org/copyright';
}
