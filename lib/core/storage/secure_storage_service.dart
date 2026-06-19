import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

final secureStorageServiceProvider = Provider<SecureStorageService>((ref) {
  return SecureStorageService(
    const FlutterSecureStorage(),
  );
});

class SecureStorageService {
  final FlutterSecureStorage _storage;

  const SecureStorageService(this._storage);

  static const String _tokenKey = 'access_token';
  static const String _sessionKey = 'auth_session';
  static const String _rememberKey = 'remember_me';

  Future<void> saveToken(String token) async {
    await _storage.write(key: _tokenKey, value: token);
  }

  Future<String?> readToken() async {
    return _storage.read(key: _tokenKey);
  }

  Future<void> saveSession(String sessionJson) async {
    await _storage.write(key: _sessionKey, value: sessionJson);
  }

  Future<String?> readSession() async {
    return _storage.read(key: _sessionKey);
  }

  Future<void> saveRememberMe(bool remember) async {
    await _storage.write(
      key: _rememberKey,
      value: remember ? 'true' : 'false',
    );
  }

  Future<bool> readRememberMe() async {
    final value = await _storage.read(key: _rememberKey);
    return value == 'true';
  }

  Future<void> clear() async {
    await _storage.deleteAll();
  }
}