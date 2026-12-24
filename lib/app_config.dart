/// What can be changed when building the app, with `--dart-define`.
class AppConfig {
  /// Google Play requires the policy to be reachable from the app. The link is
  /// hidden as long as there is no page to open.
  static const privacyPolicyUrl = String.fromEnvironment('PRIVACY_POLICY_URL');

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
