/// [DefaultReminderPlanner] 的单元测试。
///
/// 用假的通知服务验证「排程引擎与通知服务的协作」，
/// 算法本身的正确性已在 `reminder_scheduler_test.dart` 覆盖。
library;

import 'package:birthday_book/data/repositories/in_memory_person_repository.dart';
import 'package:birthday_book/data/services/reminder_planner.dart';
import 'package:birthday_book/domain/models/person.dart';
import 'package:birthday_book/domain/models/reminder_rule.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_notification_service.dart';

DateTime fixedClock() => DateTime(2026, 3, 1);

Person buildPerson({
  String name = '妈妈',
  int month = 3,
  int day = 24,
}) {
  final now = fixedClock();
  return Person(
    id: 0,
    kind: PersonKind.real,
    displayName: name,
    birthMonth: month,
    birthDay: day,
    createdAt: now,
    updatedAt: now,
  );
}

ReminderRule buildRule({
  required int personId,
  int offsetDays = 0,
}) {
  return ReminderRule(
    id: 0,
    personId: personId,
    offsetDays: offsetDays,
    minuteOfDay: 9 * 60,
  );
}

void main() {
  late InMemoryPersonRepository repo;
  late FakeNotificationService notifications;
  late DefaultReminderPlanner planner;

  setUp(() {
    repo = InMemoryPersonRepository(clock: fixedClock);
    notifications = FakeNotificationService();
    planner = DefaultReminderPlanner(
      repository: repo,
      notificationService: notifications,
      clock: fixedClock,
    );
  });

  tearDown(() {
    repo.dispose();
  });

  group('rebuild 基本流程', () {
    test('为空数据库重建：不排任何通知', () async {
      final result = await planner.rebuild();

      expect(result.reminders, isEmpty);
      expect(notifications.scheduled, isEmpty);
      expect(notifications.cancelAllCount, 1, reason: '应至少清空一次旧排程');
    });

    test('添加人物后能排程默认的 2 条提醒', () async {
      await repo.create(buildPerson());
      final result = await planner.rebuild();

      expect(result.reminders.length, 2, reason: '默认提前 3 天 + 当天');
      expect(notifications.scheduled.length, 2);
    });

    test('排程的提醒时间正确', () async {
      await repo.create(buildPerson(month: 3, day: 24));
      await planner.rebuild();

      final times = notifications.scheduled
          .map((s) => s.reminder.fireAt)
          .toList()
        ..sort();

      expect(times[0], DateTime(2026, 3, 21, 9, 0), reason: '提前 3 天');
      expect(times[1], DateTime(2026, 3, 24, 9, 0), reason: '当天');
    });

    test('通知 ID 从 1000 开始递增', () async {
      await repo.create(buildPerson());
      await planner.rebuild();

      final ids = notifications.scheduled.map((s) => s.id).toList();
      expect(ids.first, 1000);
      expect(ids.last, 1001);
    });

    test('多人排程会按时间排序后分配 ID', () async {
      await repo.create(buildPerson(name: 'A', month: 3, day: 5));
      await repo.create(buildPerson(name: 'B', month: 3, day: 20));
      await planner.rebuild();

      // 排程顺序应与时间升序一致
      final times = notifications.scheduled
          .map((s) => s.reminder.fireAt)
          .toList();
      for (var i = 1; i < times.length; i++) {
        expect(
          times[i].isAfter(times[i - 1]) || times[i] == times[i - 1],
          isTrue,
          reason: '排程顺序应按时间升序',
        );
      }
    });
  });

  group('精确模式', () {
    test('默认使用非精确模式', () async {
      await repo.create(buildPerson());
      await planner.rebuild();

      expect(
        notifications.scheduled.every((s) => s.exact == false),
        isTrue,
      );
    });

    test('exact=true 时全部使用精确模式', () async {
      await repo.create(buildPerson());
      await planner.rebuild(exact: true);

      expect(
        notifications.scheduled.every((s) => s.exact == true),
        isTrue,
      );
    });
  });

  group('重建时清空旧排程', () {
    test('每次 rebuild 都先 cancelAll', () async {
      await repo.create(buildPerson());
      await planner.rebuild();
      expect(notifications.cancelAllCount, 1);

      await planner.rebuild();
      expect(notifications.cancelAllCount, 2);
    });

    test('修改生日后重建，排程时间随之更新', () async {
      final id = await repo.create(buildPerson(month: 3, day: 24));
      await planner.rebuild();

      final before = notifications.scheduled.last.reminder.fireAt;
      expect(before, DateTime(2026, 3, 24, 9, 0));

      // 改成 3/10
      final person = await repo.findById(id);
      await repo.update(person!.copyWith(birthDay: 10));

      notifications.scheduled.clear();
      await planner.rebuild();

      final after = notifications.scheduled.last.reminder.fireAt;
      expect(after, DateTime(2026, 3, 10, 9, 0));
    });

    test('删除人物后重建，不再排其提醒', () async {
      final id = await repo.create(buildPerson());
      await planner.rebuild();
      expect(notifications.scheduled.length, 2);

      await repo.delete(id);
      notifications.scheduled.clear();
      final result = await planner.rebuild();

      expect(result.reminders, isEmpty);
      expect(notifications.scheduled, isEmpty);
    });

    test('停用规则后重建，不再排该条', () async {
      final id = await repo.create(buildPerson());
      final rules = await repo.rulesOf(id);
      final advance = rules.firstWhere((r) => r.offsetDays == 3);

      await repo.updateRule(advance.copyWith(enabled: false));

      notifications.scheduled.clear();
      final result = await planner.rebuild();

      expect(result.reminders.length, 1);
      expect(result.reminders.first.offsetDays, 0);
    });
  });

  group('cancelAll', () {
    test('清空所有排程', () async {
      await repo.create(buildPerson());
      await planner.rebuild();
      expect(notifications.activeIds, isNotEmpty);

      await planner.cancelAll();

      expect(notifications.activeIds, isEmpty);
    });
  });

  group('错误处理', () {
    test('排程抛异常时返回空结果而不崩溃', () async {
      await repo.create(buildPerson());
      notifications.throwOnSchedule = Exception('模拟失败');

      final result = await planner.rebuild();

      expect(result.reminders, isEmpty);
    });
  });

  group('通知内容', () {
    test('当天提醒的类型标记为 today', () async {
      await repo.create(buildPerson(month: 3, day: 24));
      await planner.rebuild();

      final sameDay = notifications.scheduled
          .firstWhere((s) => s.reminder.offsetDays == 0);
      expect(sameDay.reminder.payload, contains('type=today'));
      expect(sameDay.reminder.title, contains('今天是'));
    });

    test('提前提醒的类型标记为 advance', () async {
      await repo.create(buildPerson(month: 3, day: 24));
      await planner.rebuild();

      final advance = notifications.scheduled
          .firstWhere((s) => s.reminder.offsetDays == 3);
      expect(advance.reminder.payload, contains('type=advance'));
      expect(advance.reminder.title, contains('还有 3 天'));
    });
  });

  group('窗口行为', () {
    test('生日在窗口外时不排程', () async {
      // 今天 3/1，生日 12/1 → 275 天后，超出 60 天窗口
      await repo.create(buildPerson(month: 12, day: 1));
      final result = await planner.rebuild();

      expect(result.reminders, isEmpty);
    });

    test('跨年生日仍能在窗口内排程', () async {
      // 用 12/25 作为「今天」，生日 1/5 → 次年，在 60 天内
      final yearEndRepo = InMemoryPersonRepository(
        clock: () => DateTime(2026, 12, 25),
      );
      final yearEndPlanner = DefaultReminderPlanner(
        repository: yearEndRepo,
        notificationService: notifications,
        clock: () => DateTime(2026, 12, 25),
      );

      await yearEndRepo.create(buildPerson(month: 1, day: 5));
      final result = await yearEndPlanner.rebuild();

      expect(result.reminders, isNotEmpty);
      expect(
        result.reminders.every((r) => r.fireAt.year == 2027 ||
            r.fireAt.year == 2026),
        isTrue,
      );

      yearEndRepo.dispose();
    });
  });
}
