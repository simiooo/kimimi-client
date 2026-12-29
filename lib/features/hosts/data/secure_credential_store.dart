import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// 主机凭据安全存储抽象（生产用 `FlutterSecureStorage`，测试用内存 fake）。
abstract interface class SecureCredentialStore {
  Future<String?> read(String key);

  Future<void> write(String key, String value);

  Future<void> delete(String key);
}

/// 主机安全存储键名约定。
abstract final class HostCredentialKeys {
  /// 直连模式官方 bearer token。
  static String hostToken(String hostId) => 'host_token:$hostId';

  /// Gateway 模式 refresh token。
  static String gatewayRefresh(String hostId) => 'gateway_refresh:$hostId';
}

/// 生产实现：包装 `FlutterSecureStorage`（Android 默认 AES-GCM + RSA 包裹）。
class FlutterSecureCredentialStore implements SecureCredentialStore {
  FlutterSecureCredentialStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) {
    return _storage.read(key: key);
  }

  @override
  Future<void> write(String key, String value) {
    return _storage.write(key: key, value: value);
  }

  @override
  Future<void> delete(String key) {
    return _storage.delete(key: key);
  }
}

/// 测试与纯 Dart 场景用的内存安全存储。
class InMemorySecureCredentialStore implements SecureCredentialStore {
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
