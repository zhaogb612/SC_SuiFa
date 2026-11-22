/// 日记模块的 Provider。
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../data/repositories/diary_repository.dart';
import '../../data/repositories/diary_unlock_service.dart';
import '../../data/services/biometric_service.dart';
import '../../data/services/secure_storage_service.dart';
import '../../domain/models/diary_entry.dart';

/// 普通日记仓储。
final diaryRepositoryProvider = Provider<DiaryRepository>((ref) {
  throw UnimplementedError(
    'diaryRepositoryProvider 必须在 main() 中通过 overrideWithValue 注入。',
  );
});

/// 加密日记仓储。
final encryptedDiaryRepositoryProvider =
    Provider<EncryptedDiaryRepository>((ref) {
  throw UnimplementedError(
    'encryptedDiaryRepositoryProvider 必须在 main() 中注入。',
  );
});

/// 安全存储服务。
final secureStorageServiceProvider = Provider<SecureStorageService>((ref) {
  throw UnimplementedError(
    'secureStorageServiceProvider 必须在 main() 中注入。',
  );
});

/// 生物识别服务。
final biometricServiceProvider = Provider<BiometricService>((ref) {
  return LocalBiometricService(
    secureStorage: ref.watch(secureStorageServiceProvider),
  );
});

/// 加密日记解锁服务。
///
/// 封装「密钥派生 → 存取 secure storage → 打开加密库」的完整流程。
/// UI 只依赖它，不直接接触 PBKDF2 或 secure storage 细节。
final diaryUnlockServiceProvider = Provider<DiaryUnlockService>((ref) {
  throw UnimplementedError(
    'diaryUnlockServiceProvider 必须在 main() 中注入。',
  );
});

/// 普通日记列表。
final diaryListProvider = StreamProvider<List<DiaryEntry>>((ref) {
  final repo = ref.watch(diaryRepositoryProvider);
  return repo.watchAll();
});

/// 加密日记的锁定状态。
///
/// 用 [Notifier] 而非已移入 legacy 的 `StateProvider`——
/// Riverpod 3.x 把 StateProvider 标为 legacy，新代码应使用 Notifier。
final diaryLockStateProvider =
    NotifierProvider<DiaryLockNotifier, DiaryLockState>(
  DiaryLockNotifier.new,
);

/// 锁定状态控制器。
class DiaryLockNotifier extends Notifier<DiaryLockState> {
  @override
  DiaryLockState build() {
    final repo = ref.watch(encryptedDiaryRepositoryProvider);
    return DiaryLockState(
      needsSetup: !repo.hasPassword,
      unlocked: repo.isUnlocked,
    );
  }

  /// 更新为已解锁。
  void markUnlocked() {
    state = state.copyWith(unlocked: true, clearError: true);
  }

  /// 更新为已上锁。
  void markLocked() {
    state = state.copyWith(unlocked: false);
  }

  /// 设置错误信息。
  void setError(String message) {
    state = state.copyWith(errorMessage: message);
  }

  /// 设置锁定截止时间。
  void setLockout(DateTime until) {
    state = state.copyWith(lockedUntil: until);
  }

  /// 清除错误。
  void clearError() {
    state = state.copyWith(clearError: true, clearLockout: true);
  }
}

/// 加密日记的锁定状态。
class DiaryLockState {
  /// 创建状态。
  const DiaryLockState({
    required this.needsSetup,
    required this.unlocked,
    this.errorMessage,
    this.lockedUntil,
  });

  /// 是否尚未设置密码（首次使用）。
  final bool needsSetup;

  /// 是否已解锁。
  final bool unlocked;

  /// 错误提示（密码错误、锁定中）。
  final String? errorMessage;

  /// 锁定截止时间（连续输错后）。
  final DateTime? lockedUntil;

  /// 是否处于暂时锁定状态。
  bool get isLockedOut {
    final until = lockedUntil;
    return until != null && DateTime.now().isBefore(until);
  }

  /// 复制并修改。
  DiaryLockState copyWith({
    bool? needsSetup,
    bool? unlocked,
    String? errorMessage,
    DateTime? lockedUntil,
    bool clearError = false,
    bool clearLockout = false,
  }) {
    return DiaryLockState(
      needsSetup: needsSetup ?? this.needsSetup,
      unlocked: unlocked ?? this.unlocked,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      lockedUntil: clearLockout ? null : (lockedUntil ?? this.lockedUntil),
    );
  }
}

/// 日记锁定逻辑。
///
/// 处理连续输错的延迟锁定，防止暴力破解。
/// 设计见 `docs/06-加密日记设计.md` §5.4。
class DiaryLockController {
  /// 连续失败多少次后开始锁定。
  static const int attemptsBeforeLockout = 5;

  /// 首次锁定时长。
  static const Duration initialLockout = Duration(seconds: 30);

  int _consecutiveFailures = 0;

  /// 当前是否处于锁定期。
  bool isLockedOut(DateTime now) {
    return _lockedUntil != null && now.isBefore(_lockedUntil!);
  }

  /// 剩余锁定秒数。
  int remainingLockSeconds(DateTime now) {
    final until = _lockedUntil;
    if (until == null) return 0;
    final diff = until.difference(now).inSeconds;
    return diff > 0 ? diff : 0;
  }

  DateTime? _lockedUntil;

  /// 记录一次失败。
  ///
  /// 返回锁定截止时间（若触发锁定），否则返回 null。
  DateTime? recordFailure(DateTime now) {
    _consecutiveFailures++;

    if (_consecutiveFailures < attemptsBeforeLockout) return null;

    // 第 5 次错误锁 30 秒，之后每次再翻倍，上限 5 分钟
    final exponent = _consecutiveFailures - attemptsBeforeLockout;
    var seconds = initialLockout.inSeconds * (1 << exponent.clamp(0, 4));
    if (seconds > 300) seconds = 300;

    _lockedUntil = now.add(Duration(seconds: seconds));
    return _lockedUntil;
  }

  /// 记录一次成功，重置计数。
  void recordSuccess() {
    _consecutiveFailures = 0;
    _lockedUntil = null;
  }

  /// 失败次数（用于 UI 提示）。
  int get consecutiveFailures => _consecutiveFailures;
}
