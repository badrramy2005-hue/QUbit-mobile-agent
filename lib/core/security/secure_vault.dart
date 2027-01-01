import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureVault {
  SecureVault([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static String _apiKeyName(String profileId) => 'byok_api_key.$profileId';
  static String _mcpTokenName(String serverId) => 'mcp_token.$serverId';

  Future<void> saveApiKey(String profileId, String apiKey) {
    return _storage.write(key: _apiKeyName(profileId), value: apiKey);
  }

  Future<String?> readApiKey(String profileId) {
    return _storage.read(key: _apiKeyName(profileId));
  }

  Future<void> deleteApiKey(String profileId) {
    return _storage.delete(key: _apiKeyName(profileId));
  }

  Future<void> saveMcpToken(String serverId, String token) {
    return _storage.write(key: _mcpTokenName(serverId), value: token);
  }

  Future<String?> readMcpToken(String serverId) {
    return _storage.read(key: _mcpTokenName(serverId));
  }

  Future<void> deleteMcpToken(String serverId) {
    return _storage.delete(key: _mcpTokenName(serverId));
  }

  Future<void> writeSecret(String name, String value) {
    return _storage.write(key: name, value: value);
  }

  Future<String?> readSecret(String name) {
    return _storage.read(key: name);
  }

  Future<void> deleteSecret(String name) {
    return _storage.delete(key: name);
  }
}
