/// [ReminderScheduler] 的单元测试。
///
/// 排程算法是提醒功能正确性的核心，必须覆盖：
/// - 窗口边界（恰好今天、恰好 60 天后）
/// - 跨年（窗口横跨 12/31）
/// - 闰年 2/29 生日
/// - 提前 0/1/N 天
/// - 停用的规则被跳过
/// - 去重与截断
library;

import 'package:birthday_book/data/services/reminder_scheduler.dart';
import 'package:birthday_book/domain/models/person.dart';
import 'package:birthday_book/domain/models/reminder_rule.dart';
import 'package:flutter_test/flutter_test.dart';

/// 构造一个人物。
Person buildPerson({
  int id = 1,
  String name = '测试',
  int month = 3,
  int day = 24,
}) {
  final now = DateTime(2026, 1, 1);
  return Person(
    id: id,
    kind: PersonKind.real,
    displayName: name,
    birthMonth: month,
    birthDay: day,
    createdAt: now,
    updatedAt: now,
  );
}

/// 构造一条规则。
ReminderRule buildRule({
  int id = 1,
  int personId = 1,
  int offsetDays = 0,
  int hour = 9,
  int minute = 0,
  bool enabled = true,
}) {
  return ReminderRule(
    id: id,
    personId: personId,
    offsetDays: offsetDays,
    minuteOfDay: hour * 60 + minute,
    enabled: enabled,
  );
}

void main() {
  group('基本排程', () {
    test('当天提醒：生日当天的 09:00', () {
      final result = ReminderScheduler.plan(
        persons: [buildPerson(month: 3, day: 24)],
        rulesByPersonId: {
          1: [buildRule(offsetDays: 0)],
        },
        now: DateTime(2026, 3, 1),
      );

      expect(result.reminders.length, 1);
      expect(result.reminders.first.fireAt, DateTime(2026, 3, 24, 9, 0));
      expect(result.reminders.first.offsetDays, 0);
      expect(result.reminders.first.isSameDay, isTrue);
    });

    test('提前 3 天：生日减去 3 天', () {
      final result = ReminderScheduler.plan(
        persons: [buildPerson(month: 3, day: 24)],
        rulesByPersonId: {
          1: [buildRule(offsetDays: 3)],
        },
        now: DateTime(2026, 3, 1),
      );

      expect(result.reminders.length, 1);
      expect(result.reminders.first.fireAt, DateTime(2026, 3, 21, 9, 0));
      expect(result.reminders.first.offsetDays, 3);
    });

    test('同一人多条规则按时间排序', () {
      final result = ReminderScheduler.plan(
        persons: [buildPerson(month: 3, day: 24)],
        rulesByPersonId: {
          1: [
            buildRule(id: 1, offsetDays: 0),
            buildRule(id: 2, offsetDays: 3),
            buildRule(id: 3, offsetDays: 7),
          ],
        },
        now: DateTime(2026, 3, 1),
      );

      expect(result.reminders.length, 3);
      // 按触发时间升序：提前 7 天 → 提前 3 天 → 当天
      expect(result.reminders[0].fireAt, DateTime(2026, 3, 17, 9, 0));
      expect(result.reminders[1].fireAt, DateTime(2026, 3, 21, 9, 0));
      expect(result.reminders[2].fireAt, DateTime(2026, 3, 24, 9, 0));
    });

    test('自定义提醒时间生效', () {
      final result = ReminderScheduler.plan(
        persons: [buildPerson(month: 3, day: 24)],
        rulesByPersonId: {
          1: [buildRule(offsetDays: 0, hour: 20, minute: 30)],
        },
        now: DateTime(2026, 3, 1),
      );

      expect(result.reminders.first.fireAt, DateTime(2026, 3, 24, 20, 30));
    });

    test('多人多规则全部参与排序', () {
      final result = ReminderScheduler.plan(
        persons: [
          buildPerson(id: 1, name: 'A', month: 3, day: 24),
          buildPerson(id: 2, name: 'B', month: 3, day: 21),
        ],
        rulesByPersonId: {
          1: [buildRule(id: 1, personId: 1, offsetDays: 0)],
          2: [buildRule(id: 2, personId: 2, offsetDays: 0)],
        },
        now: DateTime(2026, 3, 1),
      );

      expect(result.reminders.length, 2);
      expect(result.reminders[0].personName, 'B');
      expect(result.reminders[1].personName, 'A');
    });
  });

  group('窗口边界', () {
    test('已过去的提醒不被排程', () {
      // now = 3/25，生日 3/24 已过，下一次在 2027 年，超出 60 天窗口
      final result = ReminderScheduler.plan(
        persons: [buildPerson(month: 3, day: 24)],
        rulesByPersonId: {
          1: [buildRule(offsetDays: 0)],
        },
        now: DateTime(2026, 3, 25),
      );

      expect(result.reminders, isEmpty);
    });

    test('恰好窗口内的提醒被保留', () {
      // now = 3/1, 生日 3/24 → 23 天后，在 60 天窗口内
      final result = ReminderScheduler.plan(
        persons: [buildPerson(month: 3, day: 24)],
        rulesByPersonId: {1: [buildRule()]},
        now: DateTime(2026, 3, 1),
      );

      expect(result.reminders.length, 1);
    });

    test('超出窗口的提醒不被排程', () {
      // now = 3/1, 生日 6/24 → 115 天后，超出 60 天
      final result = ReminderScheduler.plan(
        persons: [buildPerson(month: 6, day: 24)],
        rulesByPersonId: {1: [buildRule()]},
        now: DateTime(2026, 3, 1),
      );

      expect(result.reminders, isEmpty);
    });

    test('自定义窗口大小', () {
      final result = ReminderScheduler.plan(
        persons: [buildPerson(month: 6, day: 24)],
        rulesByPersonId: {1: [buildRule()]},
        config: const SchedulingConfig(horizonDays: 200),
        now: DateTime(2026, 3, 1),
      );

      expect(result.reminders.length, 1);
      expect(result.reminders.first.fireAt, DateTime(2026, 6, 24, 9, 0));
    });

    test('今天已过提醒时刻则不排程', () {
      // now = 3/24 10:00，当天提醒是 09:00，已过
      final result = ReminderScheduler.plan(
        persons: [buildPerson(month: 3, day: 24)],
        rulesByPersonId: {1: [buildRule(offsetDays: 0, hour: 9)]},
        now: DateTime(2026, 3, 24, 10, 0),
      );

      expect(result.reminders, isEmpty);
    });

    test('今天未到提醒时刻则排程', () {
      // now = 3/24 08:00，当天提醒是 09:00，还没到
      final result = ReminderScheduler.plan(
        persons: [buildPerson(month: 3, day: 24)],
        rulesByPersonId: {1: [buildRule(offsetDays: 0, hour: 9)]},
        now: DateTime(2026, 3, 24, 8, 0),
      );

      expect(result.reminders.length, 1);
      expect(result.reminders.first.fireAt, DateTime(2026, 3, 24, 9, 0));
    });
  });

  group('跨年', () {
    test('窗口横跨 12/31 时能排到次年的生日', () {
      // now = 12/25，生日 1/5 → 次年的 1/5，在窗口内
      final result = ReminderScheduler.plan(
        persons: [buildPerson(month: 1, day: 5)],
        rulesByPersonId: {1: [buildRule(offsetDays: 0)]},
        now: DateTime(2026, 12, 25),
      );

      expect(result.reminders.length, 1);
      expect(result.reminders.first.fireAt, DateTime(2027, 1, 5, 9, 0));
    });

    test('提前提醒跨年：1/2 生日提前 3 天落在 12/30', () {
      final result = ReminderScheduler.plan(
        persons: [buildPerson(month: 1, day: 2)],
        rulesByPersonId: {1: [buildRule(offsetDays: 3)]},
        now: DateTime(2026, 12, 25),
      );

      expect(result.reminders.length, 1);
      expect(result.reminders.first.fireAt, DateTime(2026, 12, 30, 9, 0));
    });

    test('12/31 查询当天生日', () {
      final result = ReminderScheduler.plan(
        persons: [buildPerson(month: 12, day: 31)],
        rulesByPersonId: {1: [buildRule(offsetDays: 0)]},
        now: DateTime(2026, 12, 30, 8, 0),
      );

      expect(result.reminders.length, 1);
      expect(result.reminders.first.fireAt, DateTime(2026, 12, 31, 9, 0));
    });
  });

  group('闰年 2/29', () {
    test('平年 2/29 生日回退到 2/28', () {
      // 2027 是平年
      final result = ReminderScheduler.plan(
        persons: [buildPerson(month: 2, day: 29)],
        rulesByPersonId: {1: [buildRule(offsetDays: 0)]},
        now: DateTime(2027, 2, 1),
      );

      expect(result.reminders.length, 1);
      expect(result.reminders.first.fireAt, DateTime(2027, 2, 28, 9, 0),
          reason: '平年 2/29 应按 2/28 提醒');
    });

    test('闰年 2/29 生日正常按 2/29', () {
      // 2028 是闰年
      final result = ReminderScheduler.plan(
        persons: [buildPerson(month: 2, day: 29)],
        rulesByPersonId: {1: [buildRule(offsetDays: 0)]},
        now: DateTime(2028, 2, 1),
      );

      expect(result.reminders.length, 1);
      expect(result.reminders.first.fireAt, DateTime(2028, 2, 29, 9, 0));
    });

    test('平年 2/29 生日提前 3 天', () {
      final result = ReminderScheduler.plan(
        persons: [buildPerson(month: 2, day: 29)],
        rulesByPersonId: {1: [buildRule(offsetDays: 3)]},
        now: DateTime(2027, 2, 1),
      );

      expect(result.reminders.length, 1);
      expect(result.reminders.first.fireAt, DateTime(2027, 2, 25, 9, 0));
    });

    test('1 月 1 日生日提前 1 天跨年回退到 12/31', () {
      final result = ReminderScheduler.plan(
        persons: [buildPerson(month: 1, day: 1)],
        rulesByPersonId: {1: [buildRule(offsetDays: 1)]},
        now: DateTime(2026, 12, 25),
      );

      expect(result.reminders.length, 1);
      expect(result.reminders.first.fireAt, DateTime(2026, 12, 31, 9, 0));
    });
  });

  group('规则过滤', () {
    test('停用的规则被跳过', () {
      final result = ReminderScheduler.plan(
        persons: [buildPerson()],
        rulesByPersonId: {
          1: [
            buildRule(id: 1, offsetDays: 0, enabled: true),
            buildRule(id: 2, offsetDays: 3, enabled: false),
          ],
        },
        now: DateTime(2026, 3, 1),
      );

      expect(result.reminders.length, 1);
      expect(result.reminders.first.ruleId, 1);
    });

    test('没有规则的人被跳过', () {
      final result = ReminderScheduler.plan(
        persons: [buildPerson()],
        rulesByPersonId: {},
        now: DateTime(2026, 3, 1),
      );

      expect(result.reminders, isEmpty);
    });

    test('规则列表为空的人被跳过', () {
      final result = ReminderScheduler.plan(
        persons: [buildPerson()],
        rulesByPersonId: {1: []},
        now: DateTime(2026, 3, 1),
      );

      expect(result.reminders, isEmpty);
    });

    test('人物没有对应规则键时被跳过', () {
      final result = ReminderScheduler.plan(
        persons: [buildPerson(id: 2)],
        rulesByPersonId: {1: [buildRule(personId: 1)]},
        now: DateTime(2026, 3, 1),
      );

      expect(result.reminders, isEmpty);
    });
  });

  group('去重与截断', () {
    test('同一规则不会重复产生相同时刻', () {
      final result = ReminderScheduler.plan(
        persons: [buildPerson()],
        rulesByPersonId: {1: [buildRule()]},
        now: DateTime(2026, 3, 1),
      );

      expect(result.reminders.length, 1);
      expect(result.wasTruncated, isFalse);
    });

    test('超出上限时截断并标记', () {
      // 20 人 × 5 条规则 = 100 条，上限设为 10
      final persons = List.generate(
        20,
        (i) => buildPerson(id: i + 1, name: 'P$i', month: 3, day: 24),
      );
      final rules = <int, List<ReminderRule>>{
        for (var i = 1; i <= 20; i++)
          i: List.generate(
            5,
            (j) => buildRule(id: i * 10 + j, personId: i, offsetDays: j),
          ),
      };

      final result = ReminderScheduler.plan(
        persons: persons,
        rulesByPersonId: rules,
        config: const SchedulingConfig(maxNotifications: 10),
        now: DateTime(2026, 3, 1),
      );

      expect(result.reminders.length, 10);
      expect(result.wasTruncated, isTrue);
      expect(result.totalBeforeLimit, 100);
      expect(result.droppedCount, 90);
    });

    test('截断保留时间最近的', () {
      final persons = [
        buildPerson(id: 1, name: '远', month: 5, day: 1),
        buildPerson(id: 2, name: '近', month: 3, day: 5),
      ];
      final rules = {
        1: [buildRule(id: 1, personId: 1, offsetDays: 0)],
        2: [buildRule(id: 2, personId: 2, offsetDays: 0)],
      };

      final result = ReminderScheduler.plan(
        persons: persons,
        rulesByPersonId: rules,
        config: const SchedulingConfig(maxNotifications: 1, horizonDays: 90),
        now: DateTime(2026, 3, 1),
      );

      expect(result.reminders.length, 1);
      expect(result.reminders.first.personName, '近',
          reason: '截断应保留时间更近的');
    });
  });

  group('通知文案', () {
    test('当天提醒文案正确', () {
      final result = ReminderScheduler.plan(
        persons: [buildPerson(name: '妈妈', month: 3, day: 24)],
        rulesByPersonId: {1: [buildRule(offsetDays: 0)]},
        now: DateTime(2026, 3, 1),
      );

      final r = result.reminders.first;
      expect(r.title, '今天是 妈妈 的生日');
      expect(r.body, '别忘了送上祝福');
      expect(r.payload, contains('type=today'));
    });

    test('提前提醒文案正确', () {
      final result = ReminderScheduler.plan(
        persons: [buildPerson(name: '妈妈', month: 3, day: 24)],
        rulesByPersonId: {1: [buildRule(offsetDays: 3)]},
        now: DateTime(2026, 3, 1),
      );

      final r = result.reminders.first;
      expect(r.title, '还有 3 天是 妈妈 的生日');
      expect(r.body, '记得提前准备');
      expect(r.payload, contains('type=advance'));
      expect(r.payload, contains('offset=3'));
    });
  });

  group('hasBirthdayWithin', () {
    test('7 天内', () {
      expect(
        ReminderScheduler.hasBirthdayWithin(
          person: buildPerson(month: 3, day: 5),
          days: 7,
          now: DateTime(2026, 3, 1),
        ),
        isTrue,
      );
    });

    test('超出 7 天', () {
      expect(
        ReminderScheduler.hasBirthdayWithin(
          person: buildPerson(month: 3, day: 20),
          days: 7,
          now: DateTime(2026, 3, 1),
        ),
        isFalse,
      );
    });
  });
}
