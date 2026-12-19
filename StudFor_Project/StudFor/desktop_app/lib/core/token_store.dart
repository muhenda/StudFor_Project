import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Stores the access token in OS-backed secure storage - NOT in plain-text preferences.
class TokenStore {
  static const _key = 'studfor_access_token';
  final _storage = const FlutterSecureStorage();

  Future<String?> read() => _storage.read(key: _key);
  Future<void> save(String token) => _storage.write(key: _key, value: token);
  Future<void> clear() => _storage.delete(key: _key);
}
