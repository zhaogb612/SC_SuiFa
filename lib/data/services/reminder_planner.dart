/// 提醒排程引擎。
///
/// 负责把「人物 + 提醒规则」翻译成「具体时刻的通知列表」，
/// 并驱动 [NotificationService] 完成排程。
///
/// **当前为骨架**：算法已明确，实现待 P4 阶段补齐。
///
/// 算法详见 `docs/05-提醒系统.md` §4。
library;

import '../services/notification_service.dart';

/// 排程引擎。
///
/// 调用时机：
/// - 应用启动
/// - 应用从后台回到前台
/// - 用户增删改人物 / 提醒规则
/// - WorkManager 每日唤醒
/// - 设备重启（BootReceiver）
abstract interface class ReminderPlanner {
  /// 重建全部排程。
  ///
  /// 流程：
  /// 1. 读取所有启用的提醒规则
  /// 2. 计算未来 [schedulingHorizonDays] 天内的触发时刻
  /// 3. 合并、去重、按时间升序排序
  /// 4. 截断到 [maxScheduledNotifications] 条
  /// 5. 取消旧的排程
  /// 6. 逐条重新排程
  /// 7. 更新 `scheduled_notifications` 表
  Future<void> rebuild();
}

/// 默认实现（骨架）。
///
/// TODO(P4): 实现完整算法。
/// 关键边界（见 docs/05-提醒系统.md §5）：
///   · 2/29 生日在平年按 2/28
///   · 跨年计算
///   · 当天与明天
///   · 用户改名/改时间后旧提醒必须被正确取消
class DefaultReminderPlanner implements ReminderPlanner {
  /// 创建排程引擎。
  DefaultReminderPlanner({
    required NotificationService notificationService,
  }) : _notificationService = notificationService;

  // ignore: unused_field
  final NotificationService _notificationService;

  @override
  Future<void> rebuild() async {
    throw UnimplementedError('ReminderPlanner 将在 P4 阶段实现。');
  }
}
