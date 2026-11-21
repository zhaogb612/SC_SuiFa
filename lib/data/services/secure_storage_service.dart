/// 安全存储服务。
///
/// 封装 `flutter_secure_storage`，用于保管加密日记的主密钥。
///
/// Android 后端为 Keystore + EncryptedSharedPreferences，
/// 密钥本身由硬件支持的 Keystore 保管，无法被导出。
///
/// **当前为骨架**：接口已定义，实现待 P5 阶段补齐。
///
/// 设计见 `docs/06-加密日记设计.md` §4。
library;

/// 安全存储的键名常量。
abstract final class SecureKeys {
  /// 加密日记主密钥（PBKDF2 派生结果的 Base64）。
  static const String diaryMasterKey = 'diary_master_key';

  /// 密钥派生使用的盐（Base64）。
  static const String diarySalt = 'diary_salt';

  /// 主密钥校验哈希（用于验证密码是否正确）。
  static const String diaryVerifier = 'diary_verifier';

  /// 备份文件的密码哈希。
  static const String backupVerifier = 'backup_verifier';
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

/// 默认实现（骨架）。
///
/// TODO(P5): 基于 flutter_secure_storage 实现。
class DefaultSecureStorageService implements SecureStorageService {
  /// 创建服务实例。
  DefaultSecureStorageService();

  @override
  Future<String?> read(String key) async {
    throw UnimplementedError('SecureStorageService 将在 P5 阶段实现。');
  }

  @override
  Future<void> write(String key, String value) async {
    throw UnimplementedError('SecureStorageService 将在 P5 阶段实现。');
  }

  @override
  Future<void> delete(String key) async {
    throw UnimplementedError('SecureStorageService 将在 P5 阶段实现。');
  }

  @override
  Future<void> deleteAll() async {
    throw UnimplementedError('SecureStorageService 将在 P5 阶段实现。');
  }
}
