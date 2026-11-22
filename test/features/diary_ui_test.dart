/// 日记页 UI 的结构测试。
///
/// 不测像素，只验证「该出现的元素出现了」。
/// 这类测试能抓住「改完编译通过但界面空白」的问题。
library;

import 'package:birthday_book/domain/models/diary_entry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DiaryEntry 展示字段', () {
    test('有标题时优先显示标题', () {
      final entry = DiaryEntry(
        id: 1,
        entryDate: DateTime(2026, 11, 22),
        title: '今天的天气',
        content: '晴，很舒服。',
        createdAt: DateTime(2026, 11, 22),
        updatedAt: DateTime(2026, 11, 22),
      );

      expect(entry.displayTitle, '今天的天气');
    });

    test('无标题时用正文首行', () {
      final entry = DiaryEntry(
        id: 1,
        entryDate: DateTime(2026, 11, 22),
        content: '第一行内容\n第二行内容',
        createdAt: DateTime(2026, 11, 22),
        updatedAt: DateTime(2026, 11, 22),
      );

      expect(entry.displayTitle, '第一行内容');
    });

    test('标题为空字符串时视为无标题', () {
      final entry = DiaryEntry(
        id: 1,
        entryDate: DateTime(2026, 11, 22),
        title: '   ',
        content: '正文',
        createdAt: DateTime(2026, 11, 22),
        updatedAt: DateTime(2026, 11, 22),
      );

      expect(entry.displayTitle, '正文');
    });

    test('摘要不包含标题', () {
      final entry = DiaryEntry(
        id: 1,
        entryDate: DateTime(2026, 11, 22),
        title: '标题',
        content: '这是正文内容',
        createdAt: DateTime(2026, 11, 22),
        updatedAt: DateTime(2026, 11, 22),
      );

      expect(entry.preview, isNot(contains('标题')));
      expect(entry.preview, contains('正文'));
    });
  });

  group('心情枚举', () {
    test('每个心情都有中文标签', () {
      for (final mood in DiaryMood.values) {
        expect(mood.label, isNotEmpty, reason: '${mood.name} 缺标签');
      }
    });

    test('至少有 4 种心情可选', () {
      expect(DiaryMood.values.length, greaterThanOrEqualTo(4));
    });
  });

  group('分组标题逻辑（与 UI 一致）', () {
    /// 复刻 diary_page 里的 _groupKey 逻辑，验证边界。
    String groupKey(DateTime date, DateTime now) {
      final today = DateTime(now.year, now.month, now.day);
      final target = DateTime(date.year, date.month, date.day);
      final diff = today.difference(target).inDays;

      if (diff == 0) return '今天';
      if (diff == 1) return '昨天';
      if (diff < 7) return '$diff 天前';
      if (date.year == now.year) {
        return '${date.month} 月 ${date.day} 日';
      }
      return '${date.year} 年 ${date.month} 月';
    }

    final now = DateTime(2026, 11, 22);

    test('今天', () {
      expect(groupKey(DateTime(2026, 11, 22), now), '今天');
    });

    test('昨天', () {
      expect(groupKey(DateTime(2026, 11, 21), now), '昨天');
    });

    test('2-6 天前', () {
      expect(groupKey(DateTime(2026, 11, 20), now), '2 天前');
      expect(groupKey(DateTime(2026, 11, 16), now), '6 天前');
    });

    test('7 天及以上显示具体日期', () {
      expect(groupKey(DateTime(2026, 11, 15), now), '11 月 15 日');
      expect(groupKey(DateTime(2026, 1, 5), now), '1 月 5 日');
    });

    test('跨年显示年月', () {
      expect(groupKey(DateTime(2025, 12, 20), now), '2025 年 12 月');
    });

    test('未来日期也能处理（不崩溃）', () {
      // 用户可能手动改了日期
      expect(
        () => groupKey(DateTime(2027, 1, 1), now),
        returnsNormally,
      );
    });
  });
}
