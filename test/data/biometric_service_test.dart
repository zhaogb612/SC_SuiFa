/// 生物识别服务的单元测试。
///
/// 用 [FakeBiometricService] 验证：
/// - 启用/禁用的状态流转
/// - 密钥的存取
/// - 可用性判断
library;

import 'package:birthday_book/data/services/biometric_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FakeBiometricService 基本行为', () {
    test('初始未启用', () async {
      final service = FakeBiometricService();
      expect(await service.isEnabled(), isFalse);
    });

    test('启用后 isEnabled 为 true', () async {
      final service = FakeBiometricService();
      await service.enable('dGVzdC1rZXk=');
      expect(await service.isEnabled(), isTrue);
    });

    test('启用后能取回密钥', () async {
      final service = FakeBiometricService();
      await service.enable('my-key');
      expect(await service.readSavedKey(), 'my-key');
    });

    test('禁用后密钥被清除', () async {
      final service = FakeBiometricService();
      await service.enable('my-key');
      await service.disable();

      expect(await service.isEnabled(), isFalse);
      expect(await service.readSavedKey(), isNull);
    });

    test('可查询可用性', () async {
      final available = FakeBiometricService();
      expect(
        await available.checkAvailability(),
        BiometricAvailability.available,
      );

      final notEnrolled = FakeBiometricService(
        availability: BiometricAvailability.notEnrolled,
      );
      expect(
        await notEnrolled.checkAvailability(),
        BiometricAvailability.notEnrolled,
      );
    });

    test('可模拟验证结果', () async {
      final ok = FakeBiometricService(nextResult: BiometricResult.success);
      expect(
        await ok.authenticate(reason: 'test'),
        BiometricResult.success,
      );

      final fail = FakeBiometricService(nextResult: BiometricResult.failed);
      expect(
        await fail.authenticate(reason: 'test'),
        BiometricResult.failed,
      );

      final cancel = FakeBiometricService(
        nextResult: BiometricResult.cancelled,
      );
      expect(
        await cancel.authenticate(reason: 'test'),
        BiometricResult.cancelled,
      );
    });
  });

  group('BiometricAvailability', () {
    test('只有 available 时 isAvailable 为 true', () {
      expect(BiometricAvailability.available.isAvailable, isTrue);

      for (final v in BiometricAvailability.values) {
        if (v == BiometricAvailability.available) continue;
        expect(v.isAvailable, isFalse, reason: '${v.name} 不应可用');
      }
    });

    test('每个状态都有说明文案', () {
      for (final v in BiometricAvailability.values) {
        expect(v.message, isNotEmpty);
      }
    });
  });

  group('BiometricResult 枚举', () {
    test('包含全部预期结果', () {
      expect(
        BiometricResult.values,
        containsAll([
          BiometricResult.success,
          BiometricResult.cancelled,
          BiometricResult.failed,
          BiometricResult.unavailable,
          BiometricResult.lockedOut,
          BiometricResult.error,
        ]),
      );
    });
  });
}
