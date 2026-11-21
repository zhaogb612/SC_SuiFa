/// 应用级错误模型。
///
/// 使用 `sealed class` 保证 switch 穷尽性检查，
/// 避免遗漏错误分支。
///
/// 展示策略见 `docs/02-架构设计.md` §6。
library;

/// 所有应用错误的基类。
sealed class AppFailure implements Exception {
  /// 创建一个应用错误。
  const AppFailure(this.message, {this.cause});

  /// 面向用户的错误描述。
  final String message;

  /// 原始异常（用于日志，不展示给用户）。
  final Object? cause;

  @override
  String toString() => '$runtimeType: $message';
}

/// 网络相关错误。
///
/// UI 表现：内联提示 + 重试按钮，不弹窗。
final class NetworkFailure extends AppFailure {
  /// 创建网络错误。
  const NetworkFailure(super.message, {super.cause});

  /// 请求超时。
  const NetworkFailure.timeout({Object? cause})
      : this('网络连接超时', cause: cause);

  /// 无网络连接。
  const NetworkFailure.offline({Object? cause})
      : this('当前无网络连接', cause: cause);

  /// 触发了上游限流。
  const NetworkFailure.rateLimited({Object? cause})
      : this('请求过于频繁，请稍后再试', cause: cause);
}

/// 数据库相关错误。
///
/// UI 表现：SnackBar + 记录日志。
final class DatabaseFailure extends AppFailure {
  /// 创建数据库错误。
  const DatabaseFailure(super.message, {super.cause});
}

/// 加密相关错误。
///
/// UI 表现：**阻断式对话框**（因为无法降级）。
final class CryptoFailure extends AppFailure {
  /// 创建加密错误。
  const CryptoFailure(super.message, {super.cause});

  /// 密码错误。
  const CryptoFailure.wrongPassword() : this('密码错误');

  /// 密码派生失败。
  const CryptoFailure.deriveFailed({Object? cause})
      : this('密钥派生失败', cause: cause);
}

/// 权限相关错误。
///
/// UI 表现：引导卡片 + 跳转系统设置。
final class PermissionFailure extends AppFailure {
  /// 创建权限错误。
  const PermissionFailure(super.message, {super.cause});

  /// 通知权限被拒绝。
  const PermissionFailure.notificationDenied()
      : this('未获得通知权限，将无法收到提醒');

  /// 精确闹钟权限被拒绝。
  const PermissionFailure.exactAlarmDenied()
      : this('未获得精确闹钟权限，提醒时间可能延后');
}

/// 输入校验错误。
///
/// UI 表现：表单内联错误提示。
final class ValidationFailure extends AppFailure {
  /// 创建校验错误。
  const ValidationFailure(super.message);
}
