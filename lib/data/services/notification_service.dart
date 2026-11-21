/// 通知服务。
///
/// 封装 `flutter_local_notifications`，对外提供业务语义的接口。
/// 上层（Repository / UI）不应直接接触插件 API。
///
/// **当前为骨架**：接口已定义，实现待 P4 阶段补齐。
///
/// 设计与约束见 `docs/05-提醒系统.md`。
library;

/// 一条待排程的通知。
class PendingReminder {
  /// 创建待排程通知。
  const PendingReminder({
    required this.personId,
    required this.fireAt,
    required this.title,
    required this.body,
    required this.purpose,
    this.ruleId,
  });

  /// 关联人物 ID。
  final int personId;

  /// 触发时刻。
  final DateTime fireAt;

  /// 通知标题。
  final String title;

  /// 通知正文。
  final String body;

  /// 用途：`'advance'` / `'today'` / `'summary'`。
  final String purpose;

  /// 关联的提醒规则 ID。
  final int? ruleId;
}

/// 通知服务接口。
abstract interface class NotificationService {
  /// 初始化插件、创建渠道、注册回调。
  ///
  /// 必须在 `main()` 中、`runApp()` 之前调用。
  Future<void> initialize();

  /// 请求通知权限（Android 13+）。
  ///
  /// 返回是否获得授权。**不应在启动时调用**——
  /// 只在用户首次添加生日后触发。
  Future<bool> requestPermission();

  /// 当前是否已获得通知权限。
  Future<bool> hasPermission();

  /// 排程一条通知，返回平台通知 ID。
  Future<int> schedule(PendingReminder reminder);

  /// 取消指定 ID 的通知。
  Future<void> cancel(int notificationId);

  /// 取消所有已排程通知。
  Future<void> cancelAll();

  /// 查询当前仍处于排程中的通知 ID 列表。
  Future<List<int>> pendingIds();
}

/// 默认实现（骨架）。
///
/// TODO(P4): 实现完整逻辑。
/// 关键约束（见 docs/05-提醒系统.md）：
///   · 精确模式需 AndroidScheduleMode.exactAllowWhileIdle + 权限
///   · 非精确模式必须**显式**指定为 inexactAllowWhileIdle
///   · 通知渠道创建后不可降级，首次必须设对
///   · 全局排程上限 200 条（低于三星 500 条系统限制）
class DefaultNotificationService implements NotificationService {
  /// 创建服务实例。
  DefaultNotificationService();

  @override
  Future<void> initialize() async {
    // TODO(P4): 初始化插件 + 创建 kNotificationChannels 中的渠道
    throw UnimplementedError('NotificationService 将在 P4 阶段实现。');
  }

  @override
  Future<bool> requestPermission() async {
    throw UnimplementedError('NotificationService 将在 P4 阶段实现。');
  }

  @override
  Future<bool> hasPermission() async {
    throw UnimplementedError('NotificationService 将在 P4 阶段实现。');
  }

  @override
  Future<int> schedule(PendingReminder reminder) async {
    throw UnimplementedError('NotificationService 将在 P4 阶段实现。');
  }

  @override
  Future<void> cancel(int notificationId) async {
    throw UnimplementedError('NotificationService 将在 P4 阶段实现。');
  }

  @override
  Future<void> cancelAll() async {
    throw UnimplementedError('NotificationService 将在 P4 阶段实现。');
  }

  @override
  Future<List<int>> pendingIds() async {
    throw UnimplementedError('NotificationService 将在 P4 阶段实现。');
  }
}
