abstract interface class AuthService {
  Future<String> getAccessToken();
  Future<String> refreshToken();
  bool isTokenValid(String token);
}

class MockAuthService implements AuthService {
  String _token = 'mock-jwt-token-ridenow-v1';
  int _refreshCount = 0;

  @override
  Future<String> getAccessToken() async => _token;

  @override
  Future<String> refreshToken() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    _refreshCount += 1;
    _token = 'mock-jwt-token-ridenow-refreshed-$_refreshCount';
    return _token;
  }

  @override
  bool isTokenValid(String token) =>
      token.startsWith('mock-jwt-token-ridenow');
}
