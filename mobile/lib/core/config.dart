/// Build-time settings, passed with --dart-define:
///   flutter run --dart-define=API_BASE_URL=https://api.example.com
///   flutter build apk --dart-define=DEMO=true
class AppConfig {
  /// Server address. 10.0.2.2 is the computer's localhost as seen from the Android emulator.
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:3000');

  /// Demo mode: the app runs on invented data with no server, for trying the screens.
  static const demo = bool.fromEnvironment('DEMO', defaultValue: false);
}
