/// contentDelta 持久化回归测试。
///
/// ═══════════════════════════════════════════════════════════════
///  守护用户反馈的 bug
/// ═══════════════════════════════════════════════════════════════
///
/// 「录音可以录制，但保存退出再打开后，它就变成了一个乱码」
///
/// 根因（两处真实缺陷）：
///
/// 1. **DriftDiaryRepository.update() 根本没写 contentDelta**
///    create() 写了，update() 漏了。
///    所以第一次保存正常，**编辑一次再保存** Delta 就被清空，
///    只剩纯文本 —— 而纯文本里 embed 只是 U+FFFC 占位符，
///    渲染出来就是乱码。
///
/// 2. **加密日记整条链路都不支持 contentDelta**
///    表没有 content_delta 列，create/update 不写，SELECT 不读。
///    所以加密日记里的附件、富文本样式必定丢失。
///
/// 这个测试用真实数据库验证：写进去什么，读出来就得是什么。
library;

import 'package:birthday_book/data/database/app_database.dart';
import 'package:birthday_book/data/repositories/drift_diary_repository.dart';
import 'package:birthday_book/domain/models/diary_entry.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late DriftDiaryRepository repo;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = DriftDiaryRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  /// 按 id 取条目（接口没有 findById，用 watchAll 代替）。
  Future<DiaryEntry?> findById(int id) async {
    final list = await repo.watchAll().first;
    for (final e in list) {
      if (e.id == id) return e;
    }
    return null;
  }

  /// 模拟一个含附件 embed 的 Delta。
  const sampleDelta =
      '[{"insert":{"sui-jian-audio":"{\\"path\\":\\"/a.m4a\\",'
      '\\"name\\":\\"a.m4a\\",\\"seconds\\":5}"}},'
      '{"insert":"\\n"}]';

  group('普通日记', () {
    test('create 会保存 contentDelta', () async {
      final id = await repo.create(
        DiaryEntry(
          id: 0,
          entryDate: DateTime(2026, 11, 25),
          content: '录音内容',
          contentDelta: sampleDelta,
          createdAt: DateTime(2026, 11, 25),
          updatedAt: DateTime(2026, 11, 25),
        ),
      );

      final found = await findById(id);
      expect(found, isNotNull);
      expect(
        found!.contentDelta,
        sampleDelta,
        reason: 'create 必须保存 Delta，否则附件无法还原',
      );
    });

    test('update 会保存 contentDelta —— 这是乱码 bug 的直接原因', () async {
      final id = await repo.create(
        DiaryEntry(
          id: 0,
          entryDate: DateTime(2026, 11, 25),
          content: '原始内容',
          contentDelta: sampleDelta,
          createdAt: DateTime(2026, 11, 25),
          updatedAt: DateTime(2026, 11, 25),
        ),
      );

      // 取出后修改再保存（模拟用户编辑）
      final original = await findById(id);
      await repo.update(
        original!.copyWith(
          content: '改了内容',
          contentDelta: '[{"insert":"新内容"},{"insert":"\\n"}]',
          updatedAt: DateTime(2026, 11, 26),
        ),
      );

      final updated = await findById(id);
      expect(
        updated!.contentDelta,
        '[{"insert":"新内容"},{"insert":"\\n"}]',
        reason: 'update 必须写 contentDelta。'
            '曾经漏掉这一行，导致「编辑保存后重开变乱码」',
      );
    });

    test('update 后 contentDelta 不会变成 null', () async {
      final id = await repo.create(
        DiaryEntry(
          id: 0,
          entryDate: DateTime(2026, 11, 25),
          content: 'x',
          contentDelta: sampleDelta,
          createdAt: DateTime(2026, 11, 25),
          updatedAt: DateTime(2026, 11, 25),
        ),
      );

      final before = await findById(id);
      await repo.update(
        before!.copyWith(
          content: 'y',
          updatedAt: DateTime(2026, 11, 26),
        ),
      );

      final after = await findById(id);
      expect(
        after!.contentDelta,
        isNotNull,
        reason: 'Delta 被清成 null 就等于丢失了所有附件',
      );
      expect(after.contentDelta, isNotEmpty);
    });

    test('只含 embed 的日记纯文本是 U+FFFC 占位符', () async {
      final id = await repo.create(
        DiaryEntry(
          id: 0,
          entryDate: DateTime(2026, 11, 25),
          // Quill 的 toPlainText 对 embed 返回 U+FFFC
          content: '\uFFFC',
          contentDelta: sampleDelta,
          createdAt: DateTime(2026, 11, 25),
          updatedAt: DateTime(2026, 11, 25),
        ),
      );

      final found = await findById(id);
      expect(
        found!.content.contains('\uFFFC'),
        isTrue,
        reason: '这解释了「乱码」的来源：'
            '纯文本无法表达附件，只能放占位符',
      );
      // 但只要 Delta 在，就能正确还原
      expect(found.contentDelta, isNotNull);
    });
  });

  group('数据库列存在性', () {
    test('diary_entries 表有 content_delta 列', () async {
      // 用一个非空值写入，能读出来就说明列存在
      final id = await repo.create(
        DiaryEntry(
          id: 0,
          entryDate: DateTime(2026, 11, 25),
          content: 'x',
          contentDelta: 'probe',
          createdAt: DateTime(2026, 11, 25),
          updatedAt: DateTime(2026, 11, 25),
        ),
      );

      final found = await findById(id);
      expect(found!.contentDelta, 'probe');
    });

    test('contentDelta 允许为 null（纯文本日记）', () async {
      final id = await repo.create(
        DiaryEntry(
          id: 0,
          entryDate: DateTime(2026, 11, 25),
          content: '纯文本',
          createdAt: DateTime(2026, 11, 25),
          updatedAt: DateTime(2026, 11, 25),
        ),
      );

      final found = await findById(id);
      expect(found!.contentDelta, isNull);
    });
  });

  group('watchAll 也返回 Delta', () {
    test('列表流里的条目带 contentDelta', () async {
      await repo.create(
        DiaryEntry(
          id: 0,
          entryDate: DateTime(2026, 11, 25),
          content: 'x',
          contentDelta: sampleDelta,
          createdAt: DateTime(2026, 11, 25),
          updatedAt: DateTime(2026, 11, 25),
        ),
      );

      final list = await repo.watchAll().first;
      expect(list, isNotEmpty);
      expect(
        list.first.contentDelta,
        sampleDelta,
        reason: '列表页如果拿不到 Delta，点进去也会丢附件',
      );
    });
  });
}
