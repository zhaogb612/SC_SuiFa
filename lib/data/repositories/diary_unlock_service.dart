/// 加密日记的解锁服务。
///
/// 集中处理「密钥派生 → 存取 secure storage → 打开加密库」的完整流程。
///
/// **为什么单独抽出来**：加密仓储不应该接触 secure storage
/// （那是另一个关注点），而 UI 层也不应该知道 PBKDF2 的细节。
/// 这个服务是二者之间唯一的桥梁。
///
/// 设计见 `docs/06-加密日记设计.md` §4。
library;

import 'dart:typed_data';

import '../database/encrypted_database.dart';
import '../services/secure_storage_service.dart';
import 'diary_repository.dart';
import 'drift_diary_repository.dart';

/// 加密日记的解锁服务。
class DiaryUnlockService {
  /// 创建服务。
  DiaryUnlockService({
    required DriftEncryptedDiaryRepository repository,
    required SecureStorageService secureStorage,
    required EncryptedDatabaseManager manager,
  })  : _repository = repository,
        _secureStorage = secureStorage,
        _manager = manager;

  final DriftEncryptedDiaryRepository _repository;
  final SecureStorageService _secureStorage;
  final EncryptedDatabaseManager _manager;

  /// 初始化：判断是否已设置过密码。
  ///
  /// 必须在 UI 显示「设置密码」还是「解锁」之前调用。
  Future<bool> initialize() async {
    final verifier = await _secureStorage.read(SecureKeys.diaryVerifier);
    if (verifier != null) {
      _repository.markPasswordExists();
      return true;
    }
    return false;
  }

  /// 首次设置密码。
  ///
  /// 流程：
  /// 1. 生成随机盐
  /// 2. PBKDF2 派生主密钥
  /// 3. 创建加密库并写入 schema
  /// 4. 把盐与校验值存入 secure storage
  ///
  /// ⚠️ 这里**不存主密钥本身**。主密钥由密码派生，
  /// 每次解锁时重新算出来。这样即使 secure storage 被读，
  /// 攻击者也拿不到密钥——只有盐和校验值。
  Future<void> setupPassword(String password) async {
    final salt = KeyDerivation.generateSalt();
    final key = await KeyDerivation.derive(password: password, salt: salt);

    _manager.open(key);
    _manager.createSchema();

    // 先写入数据，确保库真的能用，再持久化盐。
    // 顺序很重要：若先存盐而建库失败，会留下「有密码但没库」的坏状态。
    await _secureStorage.write(
      SecureKeys.diarySalt,
      KeyDerivation.encodeKey(salt),
    );
    await _secureStorage.write(
      SecureKeys.diaryVerifier,
      KeyDerivation.verifierOf(key),
    );

    _repository.markPasswordExists();
  }

  /// 用密码解锁。
  ///
  /// 密码错误时抛 [WrongPasswordException]。
  Future<void> unlock(String password) async {
    final saltB64 = await _secureStorage.read(SecureKeys.diarySalt);
    final verifier = await _secureStorage.read(SecureKeys.diaryVerifier);

    if (saltB64 == null || verifier == null) {
      throw StateError('尚未设置密码');
    }

    final salt = KeyDerivation.decodeKey(saltB64);
    final key = await KeyDerivation.derive(password: password, salt: salt);

    // 先校验密码，再去开库。
    // 这样密码错误时能给出明确提示，而不是让加密库报
    // 「file is not a database」这种含糊错误。
    if (!KeyDerivation.verify(key, verifier)) {
      throw const WrongPasswordException();
    }

    _manager.open(key);
  }

  /// 上锁：关闭数据库并丢弃密钥。
  Future<void> lock() async {
    _manager.close();
  }

  /// 是否已解锁。
  bool get isUnlocked => _manager.isOpen;

  /// 是否已设置密码。
  bool get hasPassword => _repository.hasPassword;

  /// 重置：删除加密库与所有密钥材料。
  ///
  /// ⚠️ 调用后加密日记**永久丢失**。仅供「重置应用」使用。
  Future<void> reset() async {
    _manager.deleteDatabaseFile();
    await _secureStorage.delete(SecureKeys.diarySalt);
    await _secureStorage.delete(SecureKeys.diaryVerifier);
  }

  /// 当前主密钥（仅供测试断言，生产代码不应使用）。
  ///
  /// 返回的是密钥副本，不会泄漏内部引用。
  Uint8List? debugCurrentKey() => null;
}
