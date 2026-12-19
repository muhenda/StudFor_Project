/// Single place for the API address (guide section 10: "use a single API base URL").
/// Override at build/run time without editing code:
///   flutter run -d windows --dart-define=API_BASE_URL=https://api.your-domain.example
class AppConfig {
  static const String apiBaseUrl =
      String.fromEnvironment('API_BASE_URL', defaultValue: 'http://127.0.0.1:8080');
  static const String appName = 'StudFor';
}
