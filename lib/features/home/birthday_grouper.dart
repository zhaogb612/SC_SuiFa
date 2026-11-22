/// 首页的生日分组逻辑。
///
/// 把人物按「距下次生日的天数」分到五个组：
/// 今天 / 七天内 / 本月 / 更远 / 已过。
///
/// **「已过」的意义**：让用户看到刚错过的生日，
/// 可以补个祝福，或提醒自己明年别忘。
/// 这是原设计缺失的部分。
library;

import '../../core/utils/birthday_calculator.dart';
import '../../domain/models/birthday_countdown.dart';
import '../../domain/models/person.dart';

/// 生日分组。
enum BirthdayGroup {
  /// 今天生日。
  today('今天'),

  /// 七天内。
  withinWeek('七天内'),

  /// 本月内（8–30 天）。
  thisMonth('本月'),

  /// 更远（> 30 天）。
  later('更远'),

  /// 今年已过。
  passed('已过');

  const BirthdayGroup(this.label);

  /// 分组标题。
  final String label;
}

/// 一个人物的展示数据。
class PersonGroupItem {
  /// 创建展示项。
  const PersonGroupItem({
    required this.person,
    required this.group,
    required this.daysUntil,
    required this.daysSince,
    this.ageAtNext,
    this.ageAtLast,
  });

  /// 人物。
  final Person person;

  /// 所属分组。
  final BirthdayGroup group;

  /// 距下次生日的天数。
  final int daysUntil;

  /// 距上次生日的天数（仅 passed 分组有意义）。
  final int daysSince;

  /// 下次生日时的年龄（无出生年份时为 null）。
  final int? ageAtNext;

  /// 上次生日时的年龄（无出生年份时为 null）。
  final int? ageAtLast;

  /// 是否属于「已过」分组。
  bool get isPassed => group == BirthdayGroup.passed;

  /// 是否今天生日。
  bool get isToday => group == BirthdayGroup.today;
}

/// 分组结果。
class GroupedBirthdays {
  /// 创建分组结果。
  const GroupedBirthdays({required this.groups});

  /// 按分组顺序排列。
  final Map<BirthdayGroup, List<PersonGroupItem>> groups;

  /// 总人数。
  int get total => groups.values.fold(0, (sum, l) => sum + l.length);

  /// 是否为空。
  bool get isEmpty => total == 0;

  /// 按展示顺序取得非空分组。
  List<MapEntry<BirthdayGroup, List<PersonGroupItem>>> get nonEmpty {
    return groups.entries
        .where((e) => e.value.isNotEmpty)
        .toList();
  }
}

/// 生日分组器。
abstract final class BirthdayGrouper {
  /// 「已过」的展示窗口（天）。
  ///
  /// 超过这个天数就不在首页展示「已过」——
  /// 已经过去两个月还提「你错过了」，没有意义。
  static const int passedWindowDays = 30;

  /// 「本月」的边界（天）。
  static const int monthWindowDays = 30;

  /// 把人物列表分组。
  ///
  /// [now] 仅供测试注入。
  static GroupedBirthdays group(
    List<Person> persons, {
    DateTime? now,
  }) {
    final today = now ?? DateTime.now();

    final buckets = <BirthdayGroup, List<PersonGroupItem>>{
      BirthdayGroup.today: [],
      BirthdayGroup.withinWeek: [],
      BirthdayGroup.thisMonth: [],
      BirthdayGroup.later: [],
      BirthdayGroup.passed: [],
    };

    for (final p in persons) {
      final daysUntil = BirthdayCalculator.daysUntil(
        month: p.birthMonth,
        day: p.birthDay,
        now: today,
      );

      final daysSince = BirthdayCalculator.daysSince(
        month: p.birthMonth,
        day: p.birthDay,
        now: today,
      );

      final BirthdayGroup group;
      if (daysUntil == 0) {
        group = BirthdayGroup.today;
      } else if (daysUntil <= 7) {
        group = BirthdayGroup.withinWeek;
      } else if (daysUntil <= monthWindowDays) {
        group = BirthdayGroup.thisMonth;
      } else if (daysSince > 0 && daysSince <= passedWindowDays) {
        // 注意：daysUntil 很大（快一年了），但 daysSince 很小，
        // 说明是**刚过去**的生日。这种情况归入「已过」。
        group = BirthdayGroup.passed;
      } else {
        group = BirthdayGroup.later;
      }

      buckets[group]!.add(
        PersonGroupItem(
          person: p,
          group: group,
          daysUntil: daysUntil,
          daysSince: daysSince,
          ageAtNext: BirthdayCalculator.ageAtNextBirthday(
            birthYear: p.birthYear,
            birthMonth: p.birthMonth,
            birthDay: p.birthDay,
            now: today,
          ),
          ageAtLast: BirthdayCalculator.ageAtLastBirthday(
            birthYear: p.birthYear,
            birthMonth: p.birthMonth,
            birthDay: p.birthDay,
            now: today,
          ),
        ),
      );
    }

    // 每组内排序
    for (final entry in buckets.entries) {
      entry.value.sort((a, b) {
        // 收藏优先
        if (a.person.isFavorite != b.person.isFavorite) {
          return a.person.isFavorite ? -1 : 1;
        }
        if (entry.key == BirthdayGroup.passed) {
          // 已过：刚过去的排前面
          return a.daysSince.compareTo(b.daysSince);
        }
        return a.daysUntil.compareTo(b.daysUntil);
      });
    }

    return GroupedBirthdays(groups: buckets);
  }

  /// 从展示项构造倒计时描述（用于复用现有组件）。
  static BirthdayCountdown countdownOf(PersonGroupItem item) {
    if (item.isPassed) {
      return BirthdayCountdown(
        days: item.daysSince,
        proximity: BirthdayProximity.passed,
      );
    }
    return BirthdayCountdown.fromDays(item.daysUntil);
  }
}
