/// 提醒排程的核心算法。
///
/// **纯 Dart**，不依赖 Flutter，也不直接接触通知插件，
/// 因此可以完整单元测试。这是 P4 中最重要的部分。
///
/// 设计依据见 `docs/05-提醒系统.md`。
///
/// ## 为什么需要「排程窗口」
///
/// Android 虽然不像 iOS 有 64 条硬限制，但仍有约束：
/// - 三星的 AlarmManager 实现有 500 条上限，超出会抛异常
/// - 排程过多会拖慢系统、增加耗电
///
/// 因此只排未来 [schedulingHorizonDays] 天内的提醒，
/// 并在总数超过 [maxNotifications] 时按时间截断。
///
/// ## 与通知服务的分工
///
/// 本类只负责「算出应该排哪些提醒」，不负责实际排程。
/// 这样算法可以脱离 Android 环境测试。
library;

import '../../core/utils/birthday_calculator.dart';
import '../../domain/models/person.dart';
import '../../domain/models/reminder_rule.dart';

/// 一条待排程的提醒（纯数据，不含平台通知 ID）。
class PlannedReminder implements Comparable<PlannedReminder> {
  /// 创建一条待排程提醒。
  const PlannedReminder({
    required this.personId,
    required this.personName,
    required this.ruleId,
    required this.offsetDays,
    required this.fireAt,
  });

  /// 关联人物 ID。
  final int personId;

  /// 人物名称（用于生成通知文案，避免排程阶段再查库）。
  final String personName;

  /// 关联的提醒规则 ID。
  final int ruleId;

  /// 提前天数。`0` 表示当天。
  final int offsetDays;

  /// 触发时刻。
  final DateTime fireAt;

  /// 是否为当天提醒。
  bool get isSameDay => offsetDays == 0;

  /// 通知标题。
  String get title {
    if (isSameDay) return '今天是 $personName 的生日';
    return '还有 $offsetDays 天是 $personName 的生日';
  }

  /// 通知正文。
  String get body {
    if (isSameDay) return '别忘了送上祝福';
    return '记得提前准备';
  }

  /// 通知负载，用于点击后跳转。
  ///
  /// 格式：`person_id=42&type=today&offset=0`
  String get payload =>
      'person_id=$personId&type=${isSameDay ? 'today' : 'advance'}'
      '&offset=$offsetDays';

  @override
  int compareTo(PlannedReminder other) {
    final byTime = fireAt.compareTo(other.fireAt);
    if (byTime != 0) return byTime;
    // 同一时刻按人物 + 规则排序，保证结果稳定（便于测试与去重）
    final byPerson = personId.compareTo(other.personId);
    if (byPerson != 0) return byPerson;
    return ruleId.compareTo(other.ruleId);
  }

  @override
  String toString() =>
      'PlannedReminder($personName, offset=$offsetDays, $fireAt)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PlannedReminder &&
          other.personId == personId &&
          other.ruleId == ruleId &&
          other.fireAt == fireAt);

  @override
  int get hashCode => Object.hash(personId, ruleId, fireAt);
}

/// 排程配置。
class SchedulingConfig {
  /// 创建配置。
  const SchedulingConfig({
    this.horizonDays = 60,
    this.maxNotifications = 200,
  });

  /// 排程窗口：只安排未来这么多天内的提醒。
  final int horizonDays;

  /// 全局排程上限。
  ///
  /// 三星的 AlarmManager 有 500 条限制，此处留足余量。
  final int maxNotifications;

  /// 默认配置（与 `docs/05-提醒系统.md` 一致）。
  static const standard = SchedulingConfig();
}

/// 排程结果。
class SchedulingResult {
  /// 创建结果。
  const SchedulingResult({
    required this.reminders,
    required this.totalBeforeLimit,
    required this.wasTruncated,
  });

  /// 实际要排程的提醒（已按时间升序、已截断）。
  final List<PlannedReminder> reminders;

  /// 截断前的总数。
  final int totalBeforeLimit;

  /// 是否因超出上限而被截断。
  final bool wasTruncated;

  /// 因截断而丢弃的数量。
  int get droppedCount => totalBeforeLimit - reminders.length;

  /// 空结果。
  static const empty = SchedulingResult(
    reminders: [],
    totalBeforeLimit: 0,
    wasTruncated: false,
  );
}

/// 排程算法。
abstract final class ReminderScheduler {
  /// 计算应该排程的提醒列表。
  ///
  /// [persons] 为全部人物，[rulesByPersonId] 为每人对应的提醒规则。
  /// 只有 `enabled` 的规则参与排程。
  ///
  /// [now] 仅供测试注入，生产代码不应传入。
  ///
  /// 算法：
  /// 1. 对每条启用的规则，计算窗口内所有触发时刻
  /// 2. 过滤掉已过去的时间点
  /// 3. 去重（同一人同一时刻只保留一条）
  /// 4. 按时间升序排序
  /// 5. 超出上限时截断（保留最近的）
  static SchedulingResult plan({
    required List<Person> persons,
    required Map<int, List<ReminderRule>> rulesByPersonId,
    SchedulingConfig config = SchedulingConfig.standard,
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final horizon = current.add(Duration(days: config.horizonDays));

    final collected = <PlannedReminder>[];

    for (final person in persons) {
      final rules = rulesByPersonId[person.id];
      if (rules == null || rules.isEmpty) continue;

      for (final rule in rules) {
        if (!rule.enabled) continue;

        for (final fireAt in _occurrencesInWindow(
          person: person,
          rule: rule,
          from: current,
          to: horizon,
        )) {
          collected.add(
            PlannedReminder(
              personId: person.id,
              personName: person.displayName,
              ruleId: rule.id,
              offsetDays: rule.offsetDays,
              fireAt: fireAt,
            ),
          );
        }
      }
    }

    // 去重：同一人、同一规则、同一时刻只保留一条。
    // 用 Set 而非 List.contains，避免 O(n²)。
    final seen = <String>{};
    final unique = <PlannedReminder>[];
    for (final r in collected) {
      final key = '${r.personId}|${r.ruleId}|${r.fireAt.millisecondsSinceEpoch}';
      if (seen.add(key)) unique.add(r);
    }

    unique.sort();

    final total = unique.length;
    final truncated = total > config.maxNotifications;
    final limited = truncated
        ? unique.sublist(0, config.maxNotifications)
        : unique;

    return SchedulingResult(
      reminders: List.unmodifiable(limited),
      totalBeforeLimit: total,
      wasTruncated: truncated,
    );
  }

  /// 计算某条规则在 [from, to) 窗口内的所有触发时刻。
  ///
  /// 生日是年度循环的，因此窗口跨年时会同时涉及今年与明年的生日。
  static Iterable<DateTime> _occurrencesInWindow({
    required Person person,
    required ReminderRule rule,
    required DateTime from,
    required DateTime to,
  }) sync* {
    // 窗口最多 60 天，跨年时最多涉及 2 个年份，遍历范围留一年余量即可。
    final startYear = from.year;
    final endYear = to.year;

    for (var year = startYear; year <= endYear; year++) {
      final birthday = BirthdayCalculator.resolveBirthday(
        year,
        person.birthMonth,
        person.birthDay,
      );

      // 提醒时刻 = 生日 - 提前天数，取该日期的指定时分
      final notifyDay = birthday.subtract(Duration(days: rule.offsetDays));
      final fireAt = DateTime(
        notifyDay.year,
        notifyDay.month,
        notifyDay.day,
        rule.hour,
        rule.minute,
      );

      // 只保留 [from, to) 区间内的时刻。
      // 用「严格大于 now」而非「大于等于」，避免把刚刚过去的时刻
      // 或当前这一分钟内已到的时刻重复排程。
      if (fireAt.isAfter(from) && fireAt.isBefore(to)) {
        yield fireAt;
      }
    }
  }

  /// 计算某人在未来 [days] 天内是否有生日（用于 UI 提示）。
  static bool hasBirthdayWithin({
    required Person person,
    required int days,
    DateTime? now,
  }) {
    final remaining = BirthdayCalculator.daysUntil(
      month: person.birthMonth,
      day: person.birthDay,
      now: now,
    );
    return remaining <= days;
  }
}
