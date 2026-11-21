/// 日记模块的单元测试。
///
/// 覆盖：
/// - 普通日记的 CRUD 与排序
/// - 加密日记的锁定生命周期
/// - 连续输错的延迟锁定机制
library;

import 'package:birthday_book/data/repositories/diary_repository.dart';
import 'package:birthday_book/data/repositories/in_memory_diary_repository.dart';
import 'package:birthday_book/domain/models/diary_entry.dart';
import 'package:birthday_book/features/diary/diary_providers.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime fixedClock() => DateTime(2026, 3, 24, 15, 30);

DiaryEntry buildEntry({
  int id = 0,
  String content = '今天天气很好',
  String? title,
  DiaryMood? mood,
  DateTime? date,
}) {
  final now = fixedClock();
  return DiaryEntry(
    id: id,
    entryDate: date ?? DateTime(now.year, now.month, now.day),
    title: title,
    content: content,
    mood: mood,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  group('普通日记', () {
    late InMemoryDiaryRepository repo;

    setUp(() => repo = InMemoryDiaryRepository(clock: fixedClock));
    tearDown(() => repo.dispose());

    test('创建后能查到', () async {
      final id = await repo.create(buildEntry(content: '第一条'));
      final list = await repo.watchAll().first;

      expect(list.length, 1);
      expect(list.first.id, id);
      expect(list.first.content, '第一条');
    });

    test('创建时写入时间戳', () async {
      final id = await repo.create(buildEntry());
      final list = await repo.watchAll().first;
      final entry = list.firstWhere((e) => e.id == id);

      expect(entry.createdAt, fixedClock());
      expect(entry.updatedAt, fixedClock());
    });

    test('按日期倒序排列', () async {
      await repo.create(buildEntry(date: DateTime(2026, 3, 1)));
      await repo.create(buildEntry(date: DateTime(2026, 3, 20)));
      await repo.create(buildEntry(date: DateTime(2026, 3, 10)));

      final list = await repo.watchAll().first;
      expect(list.map((e) => e.entryDate.day).toList(), [20, 10, 1]);
    });

    test('更新日记', () async {
      final id = await repo.create(buildEntry(content: '原文'));
      final list = await repo.watchAll().first;
      final entry = list.first;

      await repo.update(entry.copyWith(content: '改过的内容'));

      final after = await repo.watchAll().first;
      expect(after.firstWhere((e) => e.id == id).content, '改过的内容');
    });

    test('删除日记', () async {
      final id = await repo.create(buildEntry());
      await repo.delete(id);

      expect(await repo.watchAll().first, isEmpty);
    });

    test('按日期查询', () async {
      await repo.create(buildEntry(date: DateTime(2026, 3, 24)));
      await repo.create(buildEntry(date: DateTime(2026, 3, 24)));
      await repo.create(buildEntry(date: DateTime(2026, 3, 25)));

      final result = await repo.findByDate(DateTime(2026, 3, 24));
      expect(result.length, 2);
    });

    test('同一天可以有多篇', () async {
      await repo.create(buildEntry(date: DateTime(2026, 3, 24)));
      await repo.create(buildEntry(date: DateTime(2026, 3, 24)));

      expect((await repo.watchAll().first).length, 2);
    });

    test('搜索正文', () async {
      await repo.create(buildEntry(content: '今天看了海'));
      await repo.create(buildEntry(content: '今天在家'));

      final results = await repo.search('海');
      expect(results.length, 1);
      expect(results.first.content, contains('海'));
    });

    test('搜索标题', () async {
      await repo.create(buildEntry(title: '旅行记录', content: '正文'));
      final results = await repo.search('旅行');

      expect(results.length, 1);
    });

    test('搜索大小写不敏感', () async {
      await repo.create(buildEntry(content: 'Hello World'));
      expect((await repo.search('hello')).length, 1);
    });

    test('空关键字返回空', () async {
      await repo.create(buildEntry());
      expect(await repo.search(''), isEmpty);
      expect(await repo.search('   '), isEmpty);
    });
  });

  group('加密日记：生命周期', () {
    late InMemoryEncryptedDiaryRepository repo;

    setUp(() => repo = InMemoryEncryptedDiaryRepository(clock: fixedClock));
    tearDown(() => repo.dispose());

    test('初始状态未设置密码', () {
      expect(repo.hasPassword, isFalse);
      expect(repo.isUnlocked, isFalse);
    });

    test('设置密码后自动解锁', () async {
      await repo.setupPassword('123456');

      expect(repo.hasPassword, isTrue);
      expect(repo.isUnlocked, isTrue);
    });

    test('上锁后无法访问', () async {
      await repo.setupPassword('123456');
      await repo.lock();

      expect(repo.isUnlocked, isFalse);
      expect(
        () => repo.watchAll().first,
        throwsA(isA<DiaryLockedException>()),
      );
    });

    test('用正确密码解锁', () async {
      await repo.setupPassword('123456');
      await repo.lock();
      await repo.unlock('123456');

      expect(repo.isUnlocked, isTrue);
    });

    test('用错误密码解锁抛异常', () async {
      await repo.setupPassword('123456');
      await repo.lock();

      expect(
        () => repo.unlock('wrong'),
        throwsA(isA<WrongPasswordException>()),
      );
      expect(repo.isUnlocked, isFalse);
    });

    test('重复设置密码抛异常', () async {
      await repo.setupPassword('123456');

      expect(
        () => repo.setupPassword('654321'),
        throwsStateError,
      );
    });

    test('修改密码需要旧密码正确', () async {
      await repo.setupPassword('old123');

      expect(
        () => repo.changePassword(oldPassword: 'wrong', newPassword: 'new123'),
        throwsA(isA<WrongPasswordException>()),
      );

      await repo.changePassword(oldPassword: 'old123', newPassword: 'new123');
      await repo.lock();
      await repo.unlock('new123');
      expect(repo.isUnlocked, isTrue);
    });

    test('未解锁时不能写入', () async {
      await repo.setupPassword('123456');
      await repo.lock();

      expect(
        () => repo.create(buildEntry()),
        throwsA(isA<DiaryLockedException>()),
      );
    });

    test('解锁后能正常读写', () async {
      await repo.setupPassword('123456');
      final id = await repo.create(buildEntry(content: '秘密'));

      final list = await repo.watchAll().first;
      expect(list.length, 1);
      expect(list.first.content, '秘密');
      expect(list.first.encrypted, isTrue, reason: '加密日记应标记 encrypted');
      expect(list.first.id, id);
    });

    test('上锁后数据仍在（只是无法访问）', () async {
      await repo.setupPassword('123456');
      await repo.create(buildEntry(content: '记忆'));

      await repo.lock();
      await repo.unlock('123456');

      final list = await repo.watchAll().first;
      expect(list.length, 1);
      expect(list.first.content, '记忆');
    });
  });

  group('连续输错的锁定机制', () {
    late DiaryLockController controller;

    setUp(() => controller = DiaryLockController());

    test('前 4 次错误不锁定', () {
      final now = DateTime(2026, 3, 24, 10, 0);

      for (var i = 0; i < 4; i++) {
        final result = controller.recordFailure(now);
        expect(result, isNull, reason: '第 ${i + 1} 次错误不应锁定');
      }

      expect(controller.isLockedOut(now), isFalse);
    });

    test('第 5 次错误锁定 30 秒', () {
      final now = DateTime(2026, 3, 24, 10, 0);

      for (var i = 0; i < 4; i++) {
        controller.recordFailure(now);
      }
      final until = controller.recordFailure(now);

      expect(until, isNotNull);
      expect(until!.difference(now).inSeconds, 30);
      expect(controller.isLockedOut(now), isTrue);
    });

    test('锁定期间剩余秒数递减', () {
      final now = DateTime(2026, 3, 24, 10, 0);
      for (var i = 0; i < 5; i++) {
        controller.recordFailure(now);
      }

      expect(controller.remainingLockSeconds(now), 30);
      expect(
        controller.remainingLockSeconds(now.add(const Duration(seconds: 10))),
        20,
      );
      expect(
        controller.remainingLockSeconds(now.add(const Duration(seconds: 40))),
        0,
        reason: '超过锁定时间后剩余应为 0',
      );
    });

    test('锁定时间到后可以再试', () {
      final now = DateTime(2026, 3, 24, 10, 0);
      for (var i = 0; i < 5; i++) {
        controller.recordFailure(now);
      }

      final later = now.add(const Duration(seconds: 31));
      expect(controller.isLockedOut(later), isFalse);
    });

    test('第 6 次错误锁定时间翻倍', () {
      final now = DateTime(2026, 3, 24, 10, 0);
      for (var i = 0; i < 5; i++) {
        controller.recordFailure(now);
      }
      final until = controller.recordFailure(now);

      expect(until!.difference(now).inSeconds, 60);
    });

    test('成功解锁后重置计数', () {
      final now = DateTime(2026, 3, 24, 10, 0);
      for (var i = 0; i < 3; i++) {
        controller.recordFailure(now);
      }
      controller.recordSuccess();

      expect(controller.consecutiveFailures, 0);
      expect(controller.isLockedOut(now), isFalse);

      // 重置后需要重新累计 5 次才锁定
      for (var i = 0; i < 4; i++) {
        expect(controller.recordFailure(now), isNull);
      }
    });

    test('锁定上限为 5 分钟', () {
      final now = DateTime(2026, 3, 24, 10, 0);
      DateTime? until;

      // 连续错很多次
      for (var i = 0; i < 20; i++) {
        until = controller.recordFailure(now);
      }

      expect(until!.difference(now).inSeconds, lessThanOrEqualTo(300));
    });
  });
}
