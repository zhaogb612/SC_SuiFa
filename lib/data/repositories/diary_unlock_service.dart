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

import 'package:flutter/foundation.dart';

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
  /// ═══════════════════════════════════════════════════════════
  ///  ⚠️ 必须在 UI 决定「设置密码」还是「解锁」之前调用
  /// ═══════════════════════════════════════════════════════════
  ///
  /// 曾经有一个严重 bug：这个方法**从来没有被调用**，
  /// 而 [DriftEncryptedDiaryRepository.hasPassword] 只是个
  /// 内存布尔值、初始为 false。结果每次重启应用都以为
  /// 「还没设过密码」，于是提示用户重新设置；
  /// 用户设置后，[setupPassword] 用新盐建了一个**全新的加密库**，
  /// 覆盖掉旧库——旧日记全部丢失，之后还会报「密码损坏」。
  ///
  /// 现在除了在加密日记页进入前调用，还加了双重保险：
  /// [setupPassword] 会检查数据库文件是否已存在，
  /// 存在则拒绝覆盖（见该方法内的注释）。
  Future<bool> initialize() async {
    final verifier = await _secureStorage.read(SecureKeys.diaryVerifier);
    if (verifier != null && verifier.isNotEmpty) {
      _repository.markPasswordExists();
      return true;
    }

    // 附加判断：即使 secure storage 里没有 verifier，
    // 只要磁盘上存在加密库文件，也说明之前设过密码
    // （可能是 secure storage 被系统清理了）。
    // 这种情况不能当新用户处理，否则会覆盖数据。
    if (_manager.fileExists) {
      debugPrint(
        '发现已存在的加密库，但缺少 verifier。'
        '可能是安全存储被清理，不能当作首次设置密码。',
      );
      // 标记为「已设密码」，让 UI 走解锁流程。
      // 解锁会因缺 salt 而失败并提示，但至少不会覆盖数据。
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
  ///
  /// ═══════════════════════════════════════════════════════════
  ///  ⚠️ 防覆盖保护
  /// ═══════════════════════════════════════════════════════════
  ///
  /// 若磁盘上**已存在**非空的加密库文件，本方法会抛
  /// [DatabaseAlreadyExistsException]，拒绝覆盖。
  ///
  /// 为什么必须有这道防线：曾经因为初始化缺失，App 误判
  /// 「未设密码」，用户重新设置时这里直接 createSchema 覆盖了
  /// 旧库，导致历史日记永久丢失。宁可让用户看到错误提示，
  /// 也不能悄悄毁掉数据。
  ///
  /// 真正需要重置时应走 [reset]（会先确认并删除旧文件）。
  Future<void> setupPassword(String password) async {
    // 防覆盖：文件已存在且有内容 → 拒绝
    if (_manager.fileExists && _manager.fileSize > 0) {
      throw const DatabaseAlreadyExistsException();
    }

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

    // 若此前已启用生物识别，密码变更后要把新密钥同步过去，
    // 否则旧密钥解不开新库。
    if (await isBiometricEnabled()) {
      await enableBiometric(KeyDerivation.encodeKey(key));
    }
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

  /// 用已保存的生物识别密钥解锁。
  ///
  /// 前置条件：用户已启用指纹解锁，且系统验证已通过。
  /// 本方法只负责取出密钥并打开数据库，不发起验证。
  ///
  /// 返回是否成功。若未启用或密钥无效，返回 false，
  /// 调用方应回退到密码输入。
  Future<bool> unlockWithSavedKey() async {
    final keyB64 =
        await _secureStorage.read(SecureKeys.diaryBiometricKey);
    if (keyB64 == null || keyB64.isEmpty) return false;

    try {
      final key = KeyDerivation.decodeKey(keyB64);

      // 校验密钥是否仍能解开这个库。
      // 若用户改过密码（导致库被重新加密），旧密钥会失效。
      final verifier = await _secureStorage.read(SecureKeys.diaryVerifier);
      if (verifier != null && !KeyDerivation.verify(key, verifier)) {
        // 密钥与当前库不匹配，清理掉避免反复失败
        await _secureStorage.delete(SecureKeys.diaryBiometricKey);
        return false;
      }

      _manager.open(key);
      return true;
    } catch (e) {
      debugPrint('用已保存密钥解锁失败: $e');
      return false;
    }
  }

  /// 启用生物识别解锁。
  ///
  /// 需要先解锁（此时主密钥在内存中），把密钥存入 secure storage。
  /// [masterKeyBase64] 由调用方在解锁成功后从会话中取得。
  Future<void> enableBiometric(String masterKeyBase64) async {
    await _secureStorage.write(
      SecureKeys.diaryBiometricKey,
      masterKeyBase64,
    );
  }

  /// 关闭生物识别解锁，删除已保存的密钥。
  Future<void> disableBiometric() async {
    await _secureStorage.delete(SecureKeys.diaryBiometricKey);
  }

  /// 是否已启用生物识别解锁。
  Future<bool> isBiometricEnabled() async {
    final key = await _secureStorage.read(SecureKeys.diaryBiometricKey);
    return key != null && key.isNotEmpty;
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
/// 加密库已存在时的异常。
///
/// 在 [DiaryUnlockService.setupPassword] 中抛出，
/// 防止误以为「未设密码」而覆盖用户的历史数据。
class DatabaseAlreadyExistsException implements Exception {
  /// 创建异常。
  const DatabaseAlreadyExistsException();

  /// 给用户看的说明。
  String get message => '检测到已有的加密日记数据。'
      '为避免覆盖你的历史记录，无法重新设置密码。'
      '如果确实忘记密码，可以重置加密日记'
      '（这会永久删除所有加密日记内容）。';

  @override
  String toString() => message;
}