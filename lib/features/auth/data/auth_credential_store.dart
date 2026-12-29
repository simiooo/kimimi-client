import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// 认证凭据安全存储抽象（绝不使用普通 SharedPreferences 明文）。
abstract interface class AuthCredentialStore {
  Future<String?> read(String key);

  Future<void> write(String key, String value);

  Future<void> delete(String key);
}

/// 认证安全存储键名（按 `host_id` 隔离）。
abstract final class AuthCredentialKeys {
  static String accessToken(String hostId) => 'access_token:$hostId';
  static String refreshToken(String hostId) => 'gateway_refresh:$hostId';
  static String activeUserId(String hostId) => 'active_user_id:$hostId';
  static String username(String hostId) => 'active_username:$hostId';
  static String systemRole(String hostId) => 'active_system_role:$hostId';
  static String gatewayBaseUrl(String hostId) => 'gateway_base_url:$hostId';

  /// 全局当前激活主机键。
  static const String activeHostId = 'active_host_id';

  static List<String> allForHost(String hostId) => <String>[
    accessToken(hostId),
    refreshToken(hostId),
    activeUserId(hostId),
    username(hostId),
    systemRole(hostId),
    gatewayBaseUrl(hostId),
  ];
}

/// 生产实现：`FlutterSecureStorage`（Android 默认 AES-GCM + KeyStore 保护）。
class FlutterSecureAuthCredentialStore implements AuthCredentialStore {
  FlutterSecureAuthCredentialStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// 内存实现（测试与纯单元测试用）。
class InMemoryAuthCredentialStore implements AuthCredentialStore {
  final Map<String, String> _values = <String, String>{};

  Map<String, String> snapshot() => Map<String, String>.unmodifiable(_values);

  bool containsKey(String key) => _values.containsKey(key);

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async {
    _values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    _values.remove(key);
  }
}
