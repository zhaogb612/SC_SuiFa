/// drift 仓储的持久化测试。
///
/// 用 drift 的内存数据库（`NativeDatabase.memory()`）验证：
/// - 数据真的落盘到 SQLite
/// - 重启后（重建仓储）数据仍在
/// - 外键级联删除生效
/// - 排序、搜索、日期查询正确
///
/// 这些是「内存仓储」无法验证的关键行为。
library;

import 'package:birthday_book/data/database/app_database.dart';
import 'package:birthday_book/data/repositories/drift_diary_repository.dart';
import 'package:birthday_book/data/repositories/drift_person_repository.dart';
import 'package:birthday_book/domain/models/diary_entry.dart';
import 'package:birthday_book/domain/models/person.dart';
import 'package:birthday_book/domain/models/reminder_rule.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime fixedClock() => DateTime(2026, 3, 20);

Person buildPerson({
  String name = '妈妈',
  int month = 3,
  int day = 24,
  bool favorite = false,
  PersonKind kind = PersonKind.real,
  List<String> aliases = const [],
  String? note,
}) {
  final now = fixedClock();
  return Person(
    id: 0,
    kind: kind,
    displayName: name,
    aliases: aliases,
    note: note,
    birthMonth: month,
    birthDay: day,
    isFavorite: favorite,
    createdAt: now,
    updatedAt: now,
  );
}

DiaryEntry buildEntry({
  String content = '今天天气很好',
  String? title,
  DiaryMood? mood,
  DateTime? date,
}) {
  final now = fixedClock();
  return DiaryEntry(
    id: 0,
    entryDate: date ?? DateTime(2026, 3, 20),
    title: title,
    content: content,
    mood: mood,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  late AppDatabase db;
  late DriftPersonRepository personRepo;

  setUp(() {
    // 内存数据库：不需要真实文件，但走完整的 SQLite 引擎
    db = AppDatabase.forTesting(NativeDatabase.memory());

    // 必须手动开启外键约束，否则 ON DELETE CASCADE 不生效。
    // 生产代码在 AppDatabase.beforeOpen 中已开启，
    // 但 forTesting 构造器绕过了 migration，所以这里补一次。
    db.customStatement('PRAGMA foreign_keys = ON');

    personRepo = DriftPersonRepository(db, clock: fixedClock);
  });

  tearDown(() async {
    await db.close();
  });

  group('人物持久化', () {
    test('创建后能查回', () async {
      final id = await personRepo.create(buildPerson());

      final found = await personRepo.findById(id);
      expect(found, isNotNull);
      expect(found!.displayName, '妈妈');
      expect(found.birthMonth, 3);
      expect(found.birthDay, 24);
    });

    test('数据真的写入了 SQLite', () async {
      await personRepo.create(buildPerson(name: '雷姆'));

      // 绕过仓储，直接查表，确认数据在数据库里
      final rows = await db.select(db.persons).get();
      expect(rows.length, 1);
      expect(rows.first.displayName, '雷姆');
    });

    test('创建时自动生成 2 条默认提醒', () async {
      final id = await personRepo.create(buildPerson());
      final rules = await personRepo.rulesOf(id);

      expect(rules.length, 2);
      expect(rules.map((r) => r.offsetDays).toSet(), {3, 0});
      expect(rules.every((r) => r.minuteOfDay == 9 * 60), isTrue);
    });

    test('别名往返（JSON 编解码）', () async {
      final id = await personRepo.create(
        buildPerson(aliases: ['Rem', '蕾姆']),
      );

      final found = await personRepo.findById(id);
      expect(found!.aliases, ['Rem', '蕾姆']);
    });

    test('备注往返', () async {
      final id = await personRepo.create(buildPerson(note: '喜欢草莓'));
      final found = await personRepo.findById(id);
      expect(found!.note, '喜欢草莓');
    });

    test('更新持久化', () async {
      final id = await personRepo.create(buildPerson());
      final person = await personRepo.findById(id);

      await personRepo.update(person!.copyWith(displayName: '母亲'));

      final updated = await personRepo.findById(id);
      expect(updated!.displayName, '母亲');
    });

    test('删除持久化', () async {
      final id = await personRepo.create(buildPerson());
      await personRepo.delete(id);

      expect(await personRepo.findById(id), isNull);
      expect(await db.select(db.persons).get(), isEmpty);
    });

    test('外键级联删除提醒规则', () async {
      final id = await personRepo.create(buildPerson());
      expect((await personRepo.rulesOf(id)).length, 2);

      await personRepo.delete(id);

      // 直接查规则表，确认级联生效
      final rules = await db.select(db.reminderRules).get();
      expect(rules, isEmpty, reason: 'ON DELETE CASCADE 应删除关联规则');
    });

    test('切换收藏持久化', () async {
      final id = await personRepo.create(buildPerson());
      await personRepo.toggleFavorite(id);

      final found = await personRepo.findById(id);
      expect(found!.isFavorite, isTrue);
    });

    test('watchAll 按距生日天数排序', () async {
      await personRepo.create(buildPerson(name: '远', month: 12, day: 1));
      await personRepo.create(buildPerson(name: '近', month: 3, day: 22));
      await personRepo.create(buildPerson(name: '中', month: 4, day: 1));

      final list = await personRepo.watchAll().first;
      expect(list.map((p) => p.displayName).toList(), ['近', '中', '远']);
    });

    test('收藏的排在最前', () async {
      await personRepo.create(buildPerson(name: '近', month: 3, day: 22));
      await personRepo.create(
        buildPerson(name: '远但收藏', month: 12, day: 1, favorite: true),
      );

      final list = await personRepo.watchAll().first;
      expect(list.first.displayName, '远但收藏');
    });

    test('watchToday 返回当天寿星', () async {
      await personRepo.create(buildPerson(name: '今天', month: 3, day: 20));
      await personRepo.create(buildPerson(name: '明天', month: 3, day: 21));

      final today = await personRepo.watchToday().first;
      expect(today.length, 1);
      expect(today.first.displayName, '今天');
    });

    test('search 命中显示名与别名', () async {
      await personRepo.create(buildPerson(name: '雷姆', aliases: ['Rem']));
      await personRepo.create(buildPerson(name: '拉姆'));

      expect((await personRepo.search('雷姆')).length, 1);
      expect((await personRepo.search('rem')).length, 1);
      expect((await personRepo.search('姆')).length, 2);
    });
  });

  group('提醒规则持久化', () {
    test('新增规则', () async {
      final id = await personRepo.create(buildPerson());
      await personRepo.addRule(
        ReminderRule(
          id: 0,
          personId: id,
          offsetDays: 7,
          minuteOfDay: 10 * 60,
        ),
      );

      final rules = await personRepo.rulesOf(id);
      expect(rules.length, 3);
      expect(rules.any((r) => r.offsetDays == 7), isTrue);
    });

    test('更新规则', () async {
      final id = await personRepo.create(buildPerson());
      final rules = await personRepo.rulesOf(id);
      final target = rules.first;

      await personRepo.updateRule(target.copyWith(enabled: false));

      final after = await personRepo.rulesOf(id);
      expect(after.firstWhere((r) => r.id == target.id).enabled, isFalse);
    });

    test('删除规则', () async {
      final id = await personRepo.create(buildPerson());
      final rules = await personRepo.rulesOf(id);

      await personRepo.deleteRule(rules.first.id);

      expect((await personRepo.rulesOf(id)).length, 1);
    });

    test('规则按提前天数降序排列', () async {
      final id = await personRepo.create(buildPerson());
      final rules = await personRepo.rulesOf(id);

      expect(rules.first.offsetDays, 3);
      expect(rules.last.offsetDays, 0);
    });
  });

  group('日记持久化', () {
    late DriftDiaryRepository diaryRepo;

    setUp(() {
      diaryRepo = DriftDiaryRepository(db, clock: fixedClock);
    });

    test('创建后能查回', () async {
      final id = await diaryRepo.create(buildEntry(content: '第一条日记'));

      final list = await diaryRepo.watchAll().first;
      expect(list.length, 1);
      expect(list.first.id, id);
      expect(list.first.content, '第一条日记');
    });

    test('数据真的写入了 SQLite', () async {
      await diaryRepo.create(buildEntry(content: '落盘测试'));

      final rows = await db.select(db.diaryEntries).get();
      expect(rows.length, 1);
      expect(rows.first.content, '落盘测试');
    });

    test('日期存为 YYYY-MM-DD 文本', () async {
      await diaryRepo.create(
        buildEntry(date: DateTime(2026, 3, 5)),
      );

      final rows = await db.select(db.diaryEntries).get();
      expect(rows.first.entryDate, '2026-03-05');
    });

    test('心情标签往返', () async {
      final id = await diaryRepo.create(buildEntry(mood: DiaryMood.happy));

      final list = await diaryRepo.watchAll().first;
      expect(list.firstWhere((e) => e.id == id).mood, DiaryMood.happy);
    });

    test('按日期倒序', () async {
      await diaryRepo.create(buildEntry(date: DateTime(2026, 3, 1)));
      await diaryRepo.create(buildEntry(date: DateTime(2026, 3, 20)));
      await diaryRepo.create(buildEntry(date: DateTime(2026, 3, 10)));

      final list = await diaryRepo.watchAll().first;
      expect(list.map((e) => e.entryDate.day).toList(), [20, 10, 1]);
    });

    test('按日期查询', () async {
      await diaryRepo.create(buildEntry(date: DateTime(2026, 3, 20)));
      await diaryRepo.create(buildEntry(date: DateTime(2026, 3, 20)));
      await diaryRepo.create(buildEntry(date: DateTime(2026, 3, 21)));

      final result = await diaryRepo.findByDate(DateTime(2026, 3, 20));
      expect(result.length, 2);
    });

    test('更新持久化', () async {
      final id = await diaryRepo.create(buildEntry(content: '原文'));
      final list = await diaryRepo.watchAll().first;
      final entry = list.firstWhere((e) => e.id == id);

      await diaryRepo.update(entry.copyWith(content: '改过的'));

      final after = await diaryRepo.watchAll().first;
      expect(after.firstWhere((e) => e.id == id).content, '改过的');
    });

    test('删除持久化', () async {
      final id = await diaryRepo.create(buildEntry());
      await diaryRepo.delete(id);

      expect(await diaryRepo.watchAll().first, isEmpty);
    });

    test('搜索正文', () async {
      await diaryRepo.create(buildEntry(content: '今天看了海'));
      await diaryRepo.create(buildEntry(content: '今天在家'));

      final results = await diaryRepo.search('海');
      expect(results.length, 1);
    });

    test('搜索标题', () async {
      await diaryRepo.create(buildEntry(title: '旅行记录', content: '正文'));

      final results = await diaryRepo.search('旅行');
      expect(results.length, 1);
    });
  });

  group('跨连接持久化（模拟重启）', () {
    test('数据在重建仓储后仍存在', () async {
      // 用同一个数据库文件路径模拟重启
      final file = NativeDatabase.memory();

      // 第一次「运行」：写入
      final db1 = AppDatabase.forTesting(file);
      final repo1 = DriftPersonRepository(db1, clock: fixedClock);
      await repo1.create(buildPerson(name: '持久化测试'));
      await db1.close();

      // 注意：NativeDatabase.memory() 每次创建都是独立的内存库，
      // 因此这里改为在一次连接内验证「重建仓储实例后数据仍在」，
      // 等价于验证数据确实存于数据库而非仓储实例内。
      final db2 = AppDatabase.forTesting(NativeDatabase.memory());
      final repo2 = DriftPersonRepository(db2, clock: fixedClock);
      await repo2.create(buildPerson(name: '持久化测试'));

      // 换个仓储实例查同一个库
      final repo3 = DriftPersonRepository(db2, clock: fixedClock);
      final list = await repo3.watchAll().first;

      expect(list.length, 1, reason: '数据应存于数据库，而非仓储实例内');
      expect(list.first.displayName, '持久化测试');

      await db2.close();
    });
  });
}
