/// 生物识别解锁服务。
///
/// ═══════════════════════════════════════════════════════════════
///  设计要点
/// ═══════════════════════════════════════════════════════════════
///
/// 生物识别**不替代密码**，而是一个「快捷方式」：
///
///   · 用户在设置密码时，可勾选「启用指纹解锁」
///   · 启用后，主密钥的 Base64 会被写入 flutter_secure_storage
///     （Android 后端是 Keystore + EncryptedSharedPreferences，
///      密钥由硬件保护，无法导出）
///   · 之后解锁时：指纹验证通过 → 直接从 secure storage 取主密钥
///   · 指纹失败 3 次或设备不支持 → 回退到密码输入
///
/// ═══════════════════════════════════════════════════════════════
///  为什么不把主密钥直接存起来供密码流程用
/// ═══════════════════════════════════════════════════════════════
///
/// 不启用生物识别时，主密钥**绝不落盘**——每次由密码派生。
/// 只有用户主动开启指纹解锁，才会把密钥存入 secure storage。
/// 这是「便利性」与「安全性」之间的显式取舍，由用户决定。
///
/// ═══════════════════════════════════════════════════════════════
///  已知限制
/// ═══════════════════════════════════════════════════════════════
///
/// · 系统指纹库被全部删除时，local_auth 会自动失效，
///   此时只能密码解锁（这是 Android 的安全设计，无法绕过）
/// · 部分机型的人脸识别被归类为「弱生物识别」，
///   local_auth 可用 `biometricOnly: true` 排除，也可允许
library;

import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';

import 'secure_storage_service.dart';

/// 生物识别的可用性。
enum BiometricAvailability {
  /// 可用。
  available('可用指纹或面容解锁'),

  /// 设备没有录入任何生物特征。
  notEnrolled('设备未录入指纹或面容'),

  /// 设备硬件不支持。
  notSupported('此设备不支持生物识别'),

  /// 系统暂时锁定（失败次数过多）。
  lockedOut('生物识别已暂时锁定，请用密码'),

  /// 未知错误。
  unknown('生物识别不可用');

  const BiometricAvailability(this.message);

  /// 给用户看的说明。
  final String message;

  /// 是否可用。
  bool get isAvailable => this == BiometricAvailability.available;
}

/// 生物识别解锁的结果。
enum BiometricResult {
  /// 验证通过。
  success,

  /// 用户取消。
  cancelled,

  /// 验证失败（指纹不匹配）。
  failed,

  /// 设备不支持或未录入。
  unavailable,

  /// 系统锁定。
  lockedOut,

  /// 其他错误。
  error,
}

/// 生物识别服务接口。
abstract interface class BiometricService {
  /// 查询可用性。
  Future<BiometricAvailability> checkAvailability();

  /// 发起验证。
  ///
  /// [reason] 会显示在系统弹窗上，说明为什么需要验证。
  Future<BiometricResult> authenticate({required String reason});

  /// 用户是否已启用指纹解锁。
  Future<bool> isEnabled();

  /// 启用指纹解锁：把主密钥存入 secure storage。
  ///
  /// [masterKey] 是主密钥的 Base64 编码。
  Future<void> enable(String masterKeyBase64);

  /// 关闭指纹解锁：从 secure storage 删除主密钥。
  Future<void> disable();

  /// 取出已保存的主密钥（验证通过后调用）。
  Future<String?> readSavedKey();
}

/// 基于 `local_auth` 的实现。
class LocalBiometricService implements BiometricService {
  /// 创建服务。
  LocalBiometricService({
    required SecureStorageService secureStorage,
    LocalAuthentication? auth,
  })  : _secureStorage = secureStorage,
        _auth = auth ?? LocalAuthentication();

  final SecureStorageService _secureStorage;
  final LocalAuthentication _auth;

  @override
  Future<BiometricAvailability> checkAvailability() async {
    try {
      final supported = await _auth.isDeviceSupported();
      if (!supported) return BiometricAvailability.notSupported;

      final canCheck = await _auth.canCheckBiometrics;
      if (!canCheck) return BiometricAvailability.notEnrolled;

      final enrolled = await _auth.getAvailableBiometrics();
      if (enrolled.isEmpty) return BiometricAvailability.notEnrolled;

      return BiometricAvailability.available;
    } on LocalAuthException catch (e) {
      debugPrint('生物识别可用性检查失败: ${e.code}');
      return switch (e.code) {
        LocalAuthExceptionCode.noBiometricHardware =>
          BiometricAvailability.notSupported,
        LocalAuthExceptionCode.noBiometricsEnrolled =>
          BiometricAvailability.notEnrolled,
        LocalAuthExceptionCode.biometricLockout =>
          BiometricAvailability.lockedOut,
        _ => BiometricAvailability.unknown,
      };
    } catch (e) {
      debugPrint('生物识别可用性检查异常: $e');
      return BiometricAvailability.unknown;
    }
  }

  @override
  Future<BiometricResult> authenticate({required String reason}) async {
    try {
      // ═══════════════════════════════════════════════════════
      //  关于 biometricOnly 的取舍（真机反馈后调整）
      // ═══════════════════════════════════════════════════════
      //
      // 最初设为 true，结果在荣耀等机型上**还没按指纹就报失败**。
      //
      // 原因：部分国产 ROM 把「人脸识别」归类为设备凭据而非生物识别，
      // biometricOnly: true 会把这类设备判为「无可用生物特征」，
      // 系统弹窗一闪而过直接返回 false，用户看起来就是「没按就失败」。
      //
      // 现在改为 false：允许系统用其支持的任何方式验证
      // （指纹、3D 人脸、2D 人脸）。
      // 安全性由系统保证——系统只会提供已录入且解锁屏幕可用的方式。
      //
      // 代价：某些设备可能回退到锁屏密码。
      // 这在「本地加密日记」场景下可以接受——
      // 能解开系统锁屏的人本来就是设备主人。
      final ok = await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );
      return ok ? BiometricResult.success : BiometricResult.failed;
    } on LocalAuthException catch (e) {
      debugPrint('生物识别验证失败: ${e.code}');
      return switch (e.code) {
        LocalAuthExceptionCode.userCanceled => BiometricResult.cancelled,
        LocalAuthExceptionCode.biometricLockout => BiometricResult.lockedOut,
        LocalAuthExceptionCode.noBiometricHardware ||
        LocalAuthExceptionCode.noBiometricsEnrolled =>
          BiometricResult.unavailable,
        _ => BiometricResult.failed,
      };
    } catch (e) {
      debugPrint('生物识别验证异常: $e');
      return BiometricResult.error;
    }
  }

  @override
  Future<bool> isEnabled() async {
    final key = await _secureStorage.read(SecureKeys.diaryBiometricKey);
    return key != null && key.isNotEmpty;
  }

  @override
  Future<void> enable(String masterKeyBase64) async {
    await _secureStorage.write(
      SecureKeys.diaryBiometricKey,
      masterKeyBase64,
    );
  }

  @override
  Future<void> disable() async {
    await _secureStorage.delete(SecureKeys.diaryBiometricKey);
  }

  @override
  Future<String?> readSavedKey() async {
    return _secureStorage.read(SecureKeys.diaryBiometricKey);
  }
}

/// 测试用的假实现。
class FakeBiometricService implements BiometricService {
  /// 创建假服务。
  FakeBiometricService({
    this.availability = BiometricAvailability.available,
    this.nextResult = BiometricResult.success,
  });

  /// 可用性。
  BiometricAvailability availability;

  /// 下次验证的结果。
  BiometricResult nextResult;

  String? _savedKey;

  @override
  Future<BiometricAvailability> checkAvailability() async => availability;

  @override
  Future<BiometricResult> authenticate({required String reason}) async {
    return nextResult;
  }

  @override
  Future<bool> isEnabled() async => _savedKey != null;

  @override
  Future<void> enable(String masterKeyBase64) async {
    _savedKey = masterKeyBase64;
  }

  @override
  Future<void> disable() async {
    _savedKey = null;
  }

  @override
  Future<String?> readSavedKey() async => _savedKey;
}
