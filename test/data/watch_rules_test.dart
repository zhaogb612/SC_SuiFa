/// 提醒规则响应式更新测试。
///
/// ═══════════════════════════════════════════════════════════════
///  守护用户抱怨的这个场景
/// ═══════════════════════════════════════════════════════════════
///
/// 「更改角色的提醒时间之后，他并没有立即更改，
///   而是我要退出应用再进入之后才会显示」
///
/// 根因：personRulesProvider 用 FutureProvider，
/// 只在首次读取时查询一次，之后永不刷新。
///
/// 修复：改成 StreamProvider + drift 的 .watch()。
///
/// 这个测试用**真实的内存数据库**验证：
/// 修改规则后，监听流必须推送新值。
library;

import 'package:birthday_book/data/database/app_database.dart';
import 'package:birthday_book/data/repositories/drift_person_repository.dart';
import 'package:birthday_book/domain/models/person.dart';
import 'package:birthday_book/domain/models/reminder_rule.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late DriftPersonRepository repo;
  late int personId;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = DriftPersonRepository(db);

    // 建一个人物
    personId = await repo.create(
      Person(
        id: 0,
        kind: PersonKind.anime,
        displayName: '测试角色',
        birthMonth: 3,
        birthDay: 24,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      ),
    );
  });

  tearDown(() async {
    await db.close();
  });

  group('watchRules 响应式', () {
    test('添加规则后流推送新值', () async {
      final emissions = <List<ReminderRule>>[];

      final sub = repo.watchRules(personId).listen(emissions.add);

      // 等第一次推送
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(emissions, isNotEmpty);
      final before = emissions.last.length;

      // 添加一条规则
      await repo.addRule(
        ReminderRule(
          id: 0,
          personId: personId,
          offsetDays: 5,
          minuteOfDay: 1200, // 20:00
          enabled: true,
        ),
      );

      await Future<void>.delayed(const Duration(milliseconds: 200));

      expect(
        emissions.last.length,
        before + 1,
        reason: '添加规则后流应推送新值',
      );
      expect(
        emissions.last.any((r) => r.offsetDays == 5),
        isTrue,
        reason: '新规则应出现在推送中',
      );

      await sub.cancel();
    });

    test('修改规则时间后流推送新值', () async {
      final ruleId = await repo.addRule(
        ReminderRule(
          id: 0,
          personId: personId,
          offsetDays: 3,
          minuteOfDay: 540, // 09:00
          enabled: true,
        ),
      );

      await Future<void>.delayed(const Duration(milliseconds: 100));

      final emissions = <List<ReminderRule>>[];
      final sub = repo.watchRules(personId).listen(emissions.add);

      await Future<void>.delayed(const Duration(milliseconds: 100));
      final before = emissions.last.firstWhere((r) => r.id == ruleId);
      expect(before.minuteOfDay, 540);

      // 改时间
      await repo.updateRule(before.copyWith(minuteOfDay: 1260)); // 21:00

      await Future<void>.delayed(const Duration(milliseconds: 200));

      final after = emissions.last.firstWhere((r) => r.id == ruleId);
      expect(
        after.minuteOfDay,
        1260,
        reason: '这正是用户抱怨的场景：改完时间后应立刻反映',
      );

      await sub.cancel();
    });

    test('删除规则后流推送新值', () async {
      final ruleId = await repo.addRule(
        ReminderRule(
          id: 0,
          personId: personId,
          offsetDays: 1,
          minuteOfDay: 600,
          enabled: true,
        ),
      );

      await Future<void>.delayed(const Duration(milliseconds: 100));

      final emissions = <List<ReminderRule>>[];
      final sub = repo.watchRules(personId).listen(emissions.add);

      await Future<void>.delayed(const Duration(milliseconds: 100));
      final before = emissions.last.length;

      await repo.deleteRule(ruleId);
      await Future<void>.delayed(const Duration(milliseconds: 200));

      expect(emissions.last.length, before - 1);

      await sub.cancel();
    });

    test('只推送某个人物的规则', () async {
      // 再建一个人
      final otherId = await repo.create(
        Person(
          id: 0,
          kind: PersonKind.real,
          displayName: '另一个人',
          birthMonth: 6,
          birthDay: 15,
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        ),
      );

      await repo.addRule(
        ReminderRule(
          id: 0,
          personId: otherId,
          offsetDays: 0,
          minuteOfDay: 480,
          enabled: true,
        ),
      );

      final emissions = <List<ReminderRule>>[];
      final sub = repo.watchRules(personId).listen(emissions.add);

      await Future<void>.delayed(const Duration(milliseconds: 200));

      // 第一个人的规则列表不应包含第二个人的
      for (final list in emissions) {
        for (final r in list) {
          expect(
            r.personId,
            personId,
            reason: '流应只包含指定人物的规则',
          );
        }
      }

      await sub.cancel();
    });
  });

  group('rulesOf 仍可用（非响应式）', () {
    test('一次性查询返回当前值', () async {
      // 注意：create() 会自动加 2 条默认规则（提前 3 天 + 当天），
      // 所以这里是「默认 2 条 + 手动 1 条」。
      final before = await repo.rulesOf(personId);

      await repo.addRule(
        ReminderRule(
          id: 0,
          personId: personId,
          offsetDays: 2,
          minuteOfDay: 900,
          enabled: true,
        ),
      );

      final rules = await repo.rulesOf(personId);
      expect(rules.length, before.length + 1);
      expect(rules.any((r) => r.offsetDays == 2), isTrue);
    });
  });
}
