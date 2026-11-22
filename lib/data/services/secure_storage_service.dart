/// 安全存储服务。
///
/// 封装 `flutter_secure_storage`，用于保管加密日记的盐与校验值。
///
/// Android 后端为 Keystore + EncryptedSharedPreferences，
/// 密钥本身由硬件支持的 Keystore 保管。
///
/// **注意**：这里存的是「盐」和「密钥校验值」，**不是主密钥本身**。
/// 主密钥每次解锁时由密码重新派生，不落盘。
///
/// 设计见 `docs/06-加密日记设计.md` §4。
library;

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// 安全存储的键名常量。
abstract final class SecureKeys {
  /// 密钥派生使用的盐（Base64）。
  static const String diarySalt = 'diary_salt';

  /// 主密钥校验值（用于验证密码是否正确）。
  static const String diaryVerifier = 'diary_verifier';

  /// 备份文件的密码哈希。
  static const String backupVerifier = 'backup_verifier';

  /// 生物识别解锁用的主密钥（Base64）。
  ///
  /// **仅当用户主动启用指纹解锁时才写入。**
  /// 未启用时不存任何形式的密钥，密码派生是唯一路径。
  static const String diaryBiometricKey = 'diary_biometric_key';
}

/// 安全存储服务接口。
abstract interface class SecureStorageService {
  /// 读取指定键的值。
  Future<String?> read(String key);

  /// 写入键值。
  Future<void> write(String key, String value);

  /// 删除指定键。
  Future<void> delete(String key);

  /// 清空所有本应用的密钥数据。
  ///
  /// ⚠️ 调用后加密日记将**永久无法解密**，仅供「重置应用」使用。
  Future<void> deleteAll();
}

/// 基于 `flutter_secure_storage` 的实现。
class FlutterSecureStorageService implements SecureStorageService {
  /// 创建服务。
  const FlutterSecureStorageService({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);

  @override
  Future<void> deleteAll() => _storage.deleteAll();
}

/// 内存实现，用于单元测试。
///
/// 不涉及任何平台通道，可在纯 Dart 测试中直接使用。
class InMemorySecureStorageService implements SecureStorageService {
  /// 创建服务。
  InMemorySecureStorageService();

  final Map<String, String> _store = {};

  /// 当前存储的所有键（供测试断言）。
  Iterable<String> get keys => _store.keys;

  @override
  Future<String?> read(String key) async => _store[key];

  @override
  Future<void> write(String key, String value) async {
    _store[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    _store.remove(key);
  }

  @override
  Future<void> deleteAll() async {
    _store.clear();
  }
}
