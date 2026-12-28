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

  /// Only for trying AI images on your own machine. Anything passed here ends
  /// up inside the built app, so a published app must call Stability AI through
  /// the backend instead.
  static const stabilityApiKey = String.fromEnvironment('STABILITY_API_KEY');

  /// True in builds that are shared with the team for review.
  static const isPreview = bool.fromEnvironment('PREVIEW');

  /// Keep this the same as in pubspec.yaml.
  static const version = '1.0.0';

  static const supportEmail = 'customcraft2024@gmail.com';
}
