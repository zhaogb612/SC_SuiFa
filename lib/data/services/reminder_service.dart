/// 提醒排程服务（全局唯一入口）。
///
/// ═══════════════════════════════════════════════════════════════
///  解决什么问题
/// ═══════════════════════════════════════════════════════════════
///
/// 曾经的 bug：排程**只在应用启动时跑一次**（main.dart 里）。
///
/// 于是：
/// · 用户改提醒时间 → 数据库变了，通知没重排 → 仍按旧时间提醒
/// · 添加新人物 → 没有通知被创建 → 永远收不到
/// · 删除人物 → 残留通知仍会弹出
///
/// 用户反馈「改了提醒时间不生效，要重启应用才生效」就是这个原因。
///
/// 本服务提供唯一入口，任何数据变更后调用 [reschedule] 即可。
///
/// ═══════════════════════════════════════════════════════════════
///  为什么用全量重建
/// ═══════════════════════════════════════════════════════════════
///
/// 增量更新要维护复杂的 ID 映射，且容易漏删。
/// 提醒量级很小（几十到几百条），全量重建不到 100ms，
/// 换来「永远不会不一致」。这是正确的取舍。
library;

import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

import '../repositories/person_repository.dart';
import 'notification_service.dart';
import 'reminder_planner.dart';

/// 排程结果摘要。
class RescheduleResult {
  /// 创建结果。
  const RescheduleResult({
    required this.count,
    required this.exact,
    this.error,
  });

  /// 已排程的通知数。
  final int count;

  /// 是否使用精确闹钟。
  final bool exact;

  /// 错误信息（若有）。
  final String? error;

  /// 是否成功。
  bool get success => error == null;
}

/// 全局提醒排程服务。
class ReminderService {
  /// 创建服务。
  ReminderService({
    required PersonRepository repository,
    NotificationService? notificationService,
  })  : _repository = repository,
        _notifications = notificationService ?? LocalNotificationService();

  final PersonRepository _repository;
  final NotificationService _notifications;

  DefaultReminderPlanner? _planner;
  bool _initialized = false;

  /// 是否有排程正在进行（防并发）。
  bool _scheduling = false;

  /// 是否有待处理的请求（排队合并）。
  bool _pending = false;

  /// 初始化通知服务。只真正执行一次。
  Future<void> initialize() async {
    if (_initialized) return;

    await _notifications.initialize();
    _planner = DefaultReminderPlanner(
      repository: _repository,
      notificationService: _notifications,
    );
    _initialized = true;
  }

  /// 重新排程。
  ///
  /// 任何会改变提醒结果的操作后都应调用：
  /// · 添加/删除人物
  /// · 修改生日
  /// · 修改提醒规则（时间、提前天数、启用状态）
  /// · 修改通知权限
  ///
  /// 并发调用会被合并——排程期间再次调用不会起第二个任务，
  /// 而是当前任务结束后再跑一次，保证最终一致。
  Future<RescheduleResult> reschedule() async {
    if (_scheduling) {
      _pending = true;
      return const RescheduleResult(count: 0, exact: false);
    }

    _scheduling = true;

    try {
      await initialize();

      // 判断精确闹钟权限。
      // 未授权时降级为非精确——仍会提醒，只是可能偏差 ±15 分钟。
      // 比完全不提醒好得多。
      var exact = false;
      try {
        exact = await Permission.scheduleExactAlarm.isGranted;
      } catch (_) {
        // 权限查询失败按非精确处理
      }

      final result = await _planner!.rebuild(exact: exact);

      debugPrint(
        '[ReminderService] 排程完成：${result.reminders.length} 条'
        '（${exact ? '精确' : '非精确'}）',
      );

      return RescheduleResult(
        count: result.reminders.length,
        exact: exact,
      );
    } catch (e) {
      debugPrint('[ReminderService] 排程失败: $e');
      return RescheduleResult(count: 0, exact: false, error: '$e');
    } finally {
      _scheduling = false;

      if (_pending) {
        _pending = false;
        _fireAndForget(reschedule());
      }
    }
  }

  /// 立刻发一条测试通知。
  ///
  /// 用户反馈「改了时间但收不到」，很难等到真实生日验证。
  /// 这个入口可立刻确认：权限、渠道、通知样式是否正常。
  Future<bool> sendTestNotification() async {
    try {
      await initialize();
      await _notifications.showTest();
      return true;
    } catch (e) {
      debugPrint('[ReminderService] 测试通知失败: $e');
      return false;
    }
  }

  /// 不等待结果的异步调用（吞掉错误，仅记录）。
  void _fireAndForget(Future<void> future) {
    future.catchError((Object e) {
      debugPrint('[ReminderService] 后台任务失败: $e');
    });
  }
}
