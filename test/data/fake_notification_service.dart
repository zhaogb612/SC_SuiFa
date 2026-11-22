/// 通知服务的假实现，用于单元测试。
///
/// 真实实现依赖 `flutter_local_notifications`，必须在设备上运行。
/// 本类记录所有调用，便于断言排程行为是否正确。
library;

import 'package:birthday_book/data/services/notification_service.dart';
import 'package:birthday_book/data/services/reminder_scheduler.dart';

/// 一次排程调用的记录。
class ScheduledCall {
  /// 创建记录。
  const ScheduledCall({
    required this.id,
    required this.reminder,
    required this.exact,
  });

  /// 平台通知 ID。
  final int id;

  /// 提醒内容。
  final PlannedReminder reminder;

  /// 是否使用精确闹钟。
  final bool exact;

  @override
  String toString() =>
      'ScheduledCall(id=$id, ${reminder.personName}, '
      'offset=${reminder.offsetDays}, exact=$exact)';
}

/// 内存中的通知服务实现。
class FakeNotificationService implements NotificationService {
  /// 所有排程调用（按调用顺序）。
  final List<ScheduledCall> scheduled = [];

  /// 当前仍处于排程状态的 ID。
  final Set<int> activeIds = {};

  /// `cancelAll` 被调用的次数。
  int cancelAllCount = 0;

  /// 是否已初始化。
  bool initialized = false;

  /// 权限状态（测试可修改）。
  bool permissionGranted = false;

  /// 若设置，`schedule` 会抛出此异常（用于测试错误处理）。
  Object? throwOnSchedule;

  @override
  Future<void> initialize() async {
    initialized = true;
  }

  @override
  Future<bool> requestPermission() async {
    permissionGranted = true;
    return true;
  }

  @override
  Future<bool> hasPermission() async => permissionGranted;

  @override
  Future<void> schedule(
    int id,
    PlannedReminder reminder, {
    required bool exact,
  }) async {
    if (throwOnSchedule != null) {
      throw throwOnSchedule!;
    }
    scheduled.add(ScheduledCall(id: id, reminder: reminder, exact: exact));
    activeIds.add(id);
  }

  @override
  Future<void> cancel(int notificationId) async {
    activeIds.remove(notificationId);
  }

  @override
  Future<void> cancelAll() async {
    cancelAllCount++;
    activeIds.clear();
    // 注意：不清空 scheduled，保留历史调用记录供断言
  }

  @override
  Future<void> showTest() async {}

  @override
  Future<List<int>> pendingIds() async => activeIds.toList()..sort();
}
