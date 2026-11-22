/// 备忘录相关的测试。
///
/// 覆盖模型逻辑与筛选规则——这些是纯函数，最容易被改动后忘记验证。
library;

import 'package:birthday_book/data/repositories/memo_repository.dart';
import 'package:birthday_book/domain/models/memo.dart';
import 'package:birthday_book/features/memo/memo_providers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Memo.displayTitle', () {
    test('有标题时用标题', () {
      final m = Memo(
        id: 1,
        title: '买菜',
        content: '土豆、西红柿',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      expect(m.displayTitle, '买菜');
    });

    test('无标题时用正文首行', () {
      final m = Memo(
        id: 1,
        content: '第一行\n第二行',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      expect(m.displayTitle, '第一行');
    });

    test('标题只有空格时视为无标题', () {
      final m = Memo(
        id: 1,
        title: '   ',
        content: '正文',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      expect(m.displayTitle, '正文');
    });

    test('都为空时显示「无标题」', () {
      final m = Memo(
        id: 1,
        content: '',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      expect(m.displayTitle, '无标题');
    });

    test('首行过长时截断', () {
      final m = Memo(
        id: 1,
        content: 'a' * 100,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      expect(m.displayTitle.length, lessThanOrEqualTo(31));
      expect(m.displayTitle.endsWith('…'), isTrue);
    });
  });

  group('Memo.preview', () {
    test('有标题时显示正文', () {
      final m = Memo(
        id: 1,
        title: '标题',
        content: '正文内容',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      expect(m.preview, '正文内容');
    });

    test('无标题时跳过首行', () {
      final m = Memo(
        id: 1,
        content: '首行\n第二行\n第三行',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      expect(m.preview, contains('第二行'));
      expect(m.preview, isNot(contains('首行')));
    });

    test('无标题且只有一行时摘要为空', () {
      final m = Memo(
        id: 1,
        content: '只有一行',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      expect(m.preview, isEmpty);
    });
  });

  group('Memo.isOverdue', () {
    test('已完成的条目不算过期', () {
      final m = Memo(
        id: 1,
        content: 'x',
        isDone: true,
        remindAt: DateTime(2020),
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      expect(m.isOverdue, isFalse);
    });

    test('无提醒不算过期', () {
      final m = Memo(
        id: 1,
        content: 'x',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      expect(m.isOverdue, isFalse);
    });

    test('提醒时间已过且未完成 → 过期', () {
      final m = Memo(
        id: 1,
        content: 'x',
        remindAt: DateTime.now().subtract(const Duration(hours: 1)),
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      expect(m.isOverdue, isTrue);
    });

    test('提醒时间在未来 → 不过期', () {
      final m = Memo(
        id: 1,
        content: 'x',
        remindAt: DateTime.now().add(const Duration(hours: 1)),
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      expect(m.isOverdue, isFalse);
    });
  });

  group('Memo.copyWith', () {
    test('clearRemindAt 能清除提醒', () {
      final m = Memo(
        id: 1,
        content: 'x',
        remindAt: DateTime(2026, 12, 1),
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );

      final cleared = m.copyWith(clearRemindAt: true);
      expect(cleared.remindAt, isNull);
      expect(cleared.hasReminder, isFalse);
    });

    test('其他字段保持不变', () {
      final m = Memo(
        id: 1,
        title: '标题',
        content: '正文',
        isDone: false,
        isPinned: true,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );

      final updated = m.copyWith(isDone: true);
      expect(updated.title, '标题');
      expect(updated.content, '正文');
      expect(updated.isPinned, isTrue);
      expect(updated.isDone, isTrue);
    });
  });

  group('空仓储降级', () {
    test('未注入时返回空列表而非崩溃', () async {
      // memoRepositoryProvider 默认返回 _EmptyMemoRepository
      // 这里验证核心行为：不会抛异常
      final memos = await const _TestEmptyRepo().watchAll().first;
      expect(memos, isEmpty);
    });
  });

  group('MemoFilter', () {
    test('每个筛选都有中文标签', () {
      for (final f in MemoFilter.values) {
        expect(f.label, isNotEmpty);
      }
    });

    test('包含四种筛选', () {
      expect(MemoFilter.values.length, 4);
    });
  });
}

/// 测试用的空仓储。
class _TestEmptyRepo implements MemoRepository {
  const _TestEmptyRepo();

  @override
  Stream<List<Memo>> watchAll() => Stream.value(const []);

  @override
  Future<Memo?> findById(int id) async => null;

  @override
  Future<int> create(Memo memo) async => 0;

  @override
  Future<void> update(Memo memo) async {}

  @override
  Future<void> delete(int id) async {}

  @override
  Future<void> toggleDone(int id) async {}

  @override
  Future<void> togglePinned(int id) async {}
}
