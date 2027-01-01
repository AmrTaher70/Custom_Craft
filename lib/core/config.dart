/// Settings that change between environments.
///
/// Override them when running or building, for example:
/// `flutter run --dart-define=API_BASE_URL=https://example.com/api`
abstract final class AppConfig {
  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://customcrafttt.somee.com/api',
  );

  /// Whether the server at [apiBaseUrl] can keep designs, as described in
  /// SERVER_DESIGNS.md. Until it can, designs stay on the device.
  static const hasCloudDesigns = bool.fromEnvironment('CLOUD_DESIGNS');

  /// The address of the server in `ai_server/`, without a slash at the end.
  /// Without it, the app hides what needs AI, and feedback goes by email. It is
  /// no secret.
  static const aiUrl = String.fromEnvironment('AI_URL');

  /// The folder with `assets/catalog/products.json` on a server, with a slash
  /// at the end. New products then arrive without an update of the app, see
  /// CATALOG.md. Without it, the app only has the products it came with.
  static const catalogUrl = String.fromEnvironment('CATALOG_URL');

  /// A list of print shops on a server, in the form of
  /// `assets/print_shops/websites.json`. Shops then change without an update of
  /// the app. Without it, the app only has the lists it came with.
  static const printShopsUrl = String.fromEnvironment('PRINT_SHOPS_URL');

  /// True in builds that are shared with the team for review.
  static const isPreview = bool.fromEnvironment('PREVIEW');

  /// The commit that a preview was made from, to know which one a tester means.
  static const build = String.fromEnvironment('BUILD');

  /// Keep this the same as in pubspec.yaml.
  static const version = '1.0.0';

  static const supportEmail = 'customcraft2024@gmail.com';
}
