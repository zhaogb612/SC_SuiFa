/// 提醒排程引擎。
///
/// 负责把「人物 + 提醒规则」翻译成「具体时刻的通知列表」，
/// 并驱动 [NotificationService] 完成排程。
///
/// 算法本身在 [ReminderScheduler]（纯逻辑，可完整测试）；
/// 本类只处理「与通知服务的交互 + 差量更新」。
///
/// 设计见 `docs/05-提醒系统.md` §4。
library;

import 'package:flutter/foundation.dart';

import '../../domain/models/person.dart';
import '../../domain/models/reminder_rule.dart';
import '../repositories/person_repository.dart';
import 'notification_service.dart';
import 'reminder_scheduler.dart';

/// 排程引擎。
abstract interface class ReminderPlanner {
  /// 重建全部排程。
  ///
  /// 调用时机：
  /// - 应用启动
  /// - 应用从后台回到前台
  /// - 用户增删改人物 / 提醒规则
  /// - WorkManager 每日唤醒
  /// - 设备重启（BootReceiver）
  ///
  /// [exact] 表示是否使用精确闹钟。为 false 时降级为非精确，
  /// 触发时间可能有 ±15 分钟偏差。
  Future<SchedulingResult> rebuild({bool exact = false});

  /// 取消全部排程（用于用户关闭提醒时）。
  Future<void> cancelAll();
}

/// 默认实现。
class DefaultReminderPlanner implements ReminderPlanner {
  /// 创建排程引擎。
  DefaultReminderPlanner({
    required PersonRepository repository,
    required NotificationService notificationService,
    SchedulingConfig config = SchedulingConfig.standard,
    DateTime Function()? clock,
  })  : _repository = repository,
        _notificationService = notificationService,
        _config = config,
        _clock = clock ?? DateTime.now;

  final PersonRepository _repository;
  final NotificationService _notificationService;
  final SchedulingConfig _config;
  final DateTime Function() _clock;

  /// 通知 ID 的分配基数。
  ///
  /// 平台通知 ID 是 `int`，需要与提醒一一对应。
  /// 这里按「排程序号」分配，从 1000 开始，
  /// 避开可能被其他用途占用的低位 ID。
  static const int _idBase = 1000;

  @override
  Future<SchedulingResult> rebuild({bool exact = false}) async {
    try {
      // 1. 读取全部人物与其规则
      final persons = await _loadAllPersons();
      final rulesByPersonId = <int, List<ReminderRule>>{};

      for (final person in persons) {
        final rules = await _repository.rulesOf(person.id);
        if (rules.isNotEmpty) {
          rulesByPersonId[person.id] = rules;
        }
      }

      // 2. 计算应排程的提醒
      final result = ReminderScheduler.plan(
        persons: persons,
        rulesByPersonId: rulesByPersonId,
        config: _config,
        now: _clock(),
      );

      // 3. 清空旧排程，再逐条重建。
      //
      // 为什么整体重建而不是差量更新：
      // 人物改名、改生日、改提醒时间都会影响已有排程，
      // 差量比对逻辑复杂且容易漏。整体重建在 200 条量级下
      // 开销可接受（每次约数十毫秒）。
      await _notificationService.cancelAll();

      // 4. 排程
      var id = _idBase;
      for (final reminder in result.reminders) {
        await _notificationService.schedule(id, reminder, exact: exact);
        id++;
      }

      if (result.wasTruncated) {
        debugPrint(
          '提醒数量超出上限（${result.totalBeforeLimit} > '
          '${_config.maxNotifications}），已截断 ${result.droppedCount} 条。'
          '建议用户合并提醒规则。',
        );
      }

      return result;
    } catch (e, st) {
      // 排程失败不应让应用崩溃。
      debugPrint('重建排程失败: $e\n$st');
      return SchedulingResult.empty;
    }
  }

  @override
  Future<void> cancelAll() async {
    await _notificationService.cancelAll();
  }

  /// 读取全部人物。
  ///
  /// Repository 只暴露了 Stream，这里取首个值即可
  /// （数据量小，且排程场景不需要持续监听）。
  Future<List<Person>> _loadAllPersons() async {
    return _repository.watchAll().first;
  }
}
