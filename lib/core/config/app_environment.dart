abstract final class AppEnvironment {
  static const appName = String.fromEnvironment(
    'APP_NAME',
    defaultValue: 'RideNow',
  );
  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://api.ridenow.example.com',
  );
  static const wsBaseUrl = String.fromEnvironment(
    'WS_BASE_URL',
    defaultValue: 'wss://ws.ridenow.example.com',
  );
  static const useMockBackend = bool.fromEnvironment(
    'USE_MOCK_BACKEND',
    defaultValue: true,
  );
  static const connectTimeout = Duration(seconds: 15);
  static const receiveTimeout = Duration(seconds: 15);
  static const locationStaleThreshold = Duration(seconds: 8);
  static const maxRetries = 2;
}
