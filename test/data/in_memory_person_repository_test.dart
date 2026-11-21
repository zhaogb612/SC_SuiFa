/// [InMemoryPersonRepository] 的单元测试。
///
/// 这个测试同时充当 [PersonRepository] 接口的**契约测试**：
/// 将来实现 `DriftPersonRepository` 时，应复用同一套断言，
/// 确保两个实现行为一致。
library;

import 'package:birthday_book/data/repositories/in_memory_person_repository.dart';
import 'package:birthday_book/data/services/character_dataset.dart';
import 'package:birthday_book/domain/models/person.dart';
import 'package:birthday_book/domain/models/reminder_rule.dart';
import 'package:flutter_test/flutter_test.dart';

/// 固定时钟，让「距生日天数」可预测。
DateTime fixedClock() => DateTime(2026, 3, 20);

Person buildPerson({
  int id = 0,
  String name = '妈妈',
  int month = 3,
  int day = 24,
  bool favorite = false,
  PersonKind kind = PersonKind.real,
}) {
  final now = fixedClock();
  return Person(
    id: id,
    kind: kind,
    displayName: name,
    birthMonth: month,
    birthDay: day,
    isFavorite: favorite,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  late InMemoryPersonRepository repo;

  setUp(() {
    repo = InMemoryPersonRepository(clock: fixedClock);
  });

  tearDown(() {
    repo.dispose();
  });

  group('create', () {
    test('返回自增 ID 并保存', () async {
      final id = await repo.create(buildPerson());
      expect(id, 1);

      final found = await repo.findById(id);
      expect(found, isNotNull);
      expect(found!.displayName, '妈妈');
      expect(found.birthMonth, 3);
      expect(found.birthDay, 24);
    });

    test('自动创建 2 条默认提醒规则', () async {
      final id = await repo.create(buildPerson());
      final rules = await repo.rulesOf(id);

      expect(rules.length, 2);
      expect(rules.map((r) => r.offsetDays).toSet(), {3, 0});
      expect(rules.every((r) => r.minuteOfDay == 9 * 60), isTrue);
      expect(rules.every((r) => r.enabled), isTrue);
    });

    test('多个 ID 递增', () async {
      final a = await repo.create(buildPerson(name: 'A'));
      final b = await repo.create(buildPerson(name: 'B'));
      expect(b, a + 1);
    });

    test('创建时写入时间戳', () async {
      final id = await repo.create(buildPerson());
      final p = await repo.findById(id);
      expect(p!.createdAt, fixedClock());
      expect(p.updatedAt, fixedClock());
    });
  });

  group('update', () {
    test('修改后能读到新值', () async {
      final id = await repo.create(buildPerson());
      final original = await repo.findById(id);

      await repo.update(original!.copyWith(displayName: '母亲大人'));

      final updated = await repo.findById(id);
      expect(updated!.displayName, '母亲大人');
    });

    test('更新不存在的人物抛异常', () async {
      expect(
        () => repo.update(buildPerson(id: 999)),
        throwsStateError,
      );
    });
  });

  group('delete', () {
    test('删除后查不到', () async {
      final id = await repo.create(buildPerson());
      await repo.delete(id);
      expect(await repo.findById(id), isNull);
    });

    test('级联删除提醒规则', () async {
      final id = await repo.create(buildPerson());
      expect((await repo.rulesOf(id)).length, 2);

      await repo.delete(id);

      expect(await repo.rulesOf(id), isEmpty);
    });
  });

  group('toggleFavorite', () {
    test('切换收藏状态', () async {
      final id = await repo.create(buildPerson());
      expect((await repo.findById(id))!.isFavorite, isFalse);

      await repo.toggleFavorite(id);
      expect((await repo.findById(id))!.isFavorite, isTrue);

      await repo.toggleFavorite(id);
      expect((await repo.findById(id))!.isFavorite, isFalse);
    });
  });

  group('watchAll 排序', () {
    test('按距下次生日天数升序', () async {
      // 今天是 3/20
      await repo.create(buildPerson(name: '远', month: 12, day: 1)); // 256 天
      await repo.create(buildPerson(name: '近', month: 3, day: 22)); // 2 天
      await repo.create(buildPerson(name: '中', month: 4, day: 1)); // 12 天

      final list = await repo.watchAll().first;
      expect(list.map((p) => p.displayName).toList(), ['近', '中', '远']);
    });

    test('收藏的置顶', () async {
      await repo.create(buildPerson(name: '近', month: 3, day: 22));
      await repo.create(
        buildPerson(name: '远但收藏', month: 12, day: 1, favorite: true),
      );

      final list = await repo.watchAll().first;
      expect(list.first.displayName, '远但收藏');
    });

    test('同一天生日按名称排序', () async {
      await repo.create(buildPerson(name: 'B', month: 5, day: 1));
      await repo.create(buildPerson(name: 'A', month: 5, day: 1));

      final list = await repo.watchAll().first;
      expect(list.map((p) => p.displayName).toList(), ['A', 'B']);
    });

    test('当天生日排最前（days = 0）', () async {
      await repo.create(buildPerson(name: '今天', month: 3, day: 20));
      await repo.create(buildPerson(name: '明天', month: 3, day: 21));

      final list = await repo.watchAll().first;
      expect(list.first.displayName, '今天');
    });
  });

  group('watchToday', () {
    test('只返回今天生日的人', () async {
      await repo.create(buildPerson(name: '今天', month: 3, day: 20));
      await repo.create(buildPerson(name: '明天', month: 3, day: 21));

      final today = await repo.watchToday().first;
      expect(today.length, 1);
      expect(today.first.displayName, '今天');
    });

    test('没有寿星时返回空列表', () async {
      await repo.create(buildPerson(name: '别人', month: 6, day: 1));
      expect(await repo.watchToday().first, isEmpty);
    });
  });

  group('search', () {
    test('按显示名搜索', () async {
      await repo.create(buildPerson(name: '妈妈'));
      await repo.create(buildPerson(name: '爸爸'));

      final results = await repo.search('妈');
      expect(results.length, 1);
      expect(results.first.displayName, '妈妈');
    });

    test('按别名搜索', () async {
      final id = await repo.create(buildPerson(name: '雷姆'));
      final p = await repo.findById(id);
      await repo.update(p!.copyWith(aliases: ['Rem']));

      final results = await repo.search('rem');
      expect(results.length, 1);
    });

    test('大小写不敏感', () async {
      final id = await repo.create(buildPerson(name: 'Rem'));
      expect((await repo.search('REM')).length, 1);
      expect(await repo.findById(id), isNotNull);
    });

    test('空关键字返回空', () async {
      await repo.create(buildPerson());
      expect(await repo.search(''), isEmpty);
      expect(await repo.search('   '), isEmpty);
    });
  });

  group('提醒规则', () {
    test('rulesOf 按提前天数降序排列', () async {
      final id = await repo.create(buildPerson());
      final rules = await repo.rulesOf(id);

      expect(rules.first.offsetDays, 3, reason: '提前 3 天应排在当天之前');
      expect(rules.last.offsetDays, 0);
    });

    test('新增规则', () async {
      final id = await repo.create(buildPerson());
      final newId = await repo.addRule(
        ReminderRule(
          id: 0,
          personId: id,
          offsetDays: 7,
          minuteOfDay: 10 * 60,
        ),
      );

      final rules = await repo.rulesOf(id);
      expect(rules.length, 3);
      expect(rules.any((r) => r.id == newId), isTrue);
      expect(rules.first.offsetDays, 7);
    });

    test('更新规则', () async {
      final id = await repo.create(buildPerson());
      final rules = await repo.rulesOf(id);
      final target = rules.first;

      await repo.updateRule(target.copyWith(enabled: false));

      final after = await repo.rulesOf(id);
      final updated = after.firstWhere((r) => r.id == target.id);
      expect(updated.enabled, isFalse);
    });

    test('删除规则', () async {
      final id = await repo.create(buildPerson());
      final rules = await repo.rulesOf(id);
      await repo.deleteRule(rules.first.id);

      expect((await repo.rulesOf(id)).length, 1);
    });
  });

  group('createFromDataset', () {
    test('把数据集记录转成人物', () async {
      final id = await repo.createFromDataset(
        const CharacterRecord(
          id: 'bgm:1',
          name: '雷姆',
          nameOriginal: 'レム',
          aliases: ['Rem'],
          month: 2,
          day: 2,
          avatar: 'https://example.com/x.jpg',
          source: 'bgm',
          sourceId: '1',
        ),
      );

      final p = await repo.findById(id);
      expect(p!.displayName, '雷姆');
      expect(p.originalName, 'レム');
      expect(p.aliases, ['Rem']);
      expect(p.kind, PersonKind.anime);
      expect(p.source, PersonSource.bgm);
      expect(p.sourceId, '1');
    });

    test('未知 source 回退为 manual', () async {
      final id = await repo.createFromDataset(
        const CharacterRecord(
          id: 'x:1',
          name: 'X',
          month: 1,
          day: 1,
          source: 'unknown',
          sourceId: '1',
        ),
      );

      final p = await repo.findById(id);
      expect(p!.source, PersonSource.manual);
    });
  });

  group('响应式更新', () {
    test('创建后 watchAll 推送新值', () async {
      final values = <List<Person>>[];
      final sub = repo.watchAll().listen(values.add);

      // 等初始值送达
      await pumpEventQueue();

      await repo.create(buildPerson(name: 'A'));
      await pumpEventQueue();

      await repo.create(buildPerson(name: 'B'));
      await pumpEventQueue();

      await sub.cancel();

      // 用 pumpEventQueue 而非单次 Future.delayed，
      // 让 Stream 的事件有机会被投递完毕，避免时序抖动。
      expect(values.length, greaterThanOrEqualTo(3), reason: '初始 + 2 次变更');
      expect(values.last.length, 2);
      expect(values.last.map((p) => p.displayName), containsAll(['A', 'B']));
    });
  });
}
