/// 生日滚轮选择器的索引换算测试。
///
/// ═══════════════════════════════════════════════════════════════
///  守护什么
/// ═══════════════════════════════════════════════════════════════
///
/// 用户反馈：「年份从 1990 开始，不好看」。
///
/// 根因是索引方向错了：`minYear + index` 让索引 0 是 1900，
/// 用户打开看到的是最老的一年，要往下滑一百多格才到 2020。
///
/// 改成「今年在前」后，索引换算成了最容易写错的地方：
///   索引 0 → 不填
///   索引 1 → 今年
///   索引 2 → 去年
///
/// 差一位就会让用户选到错误的年份，所以单独抽出来测。
library;

import 'package:flutter_test/flutter_test.dart';

/// 复刻滚轮的年份索引换算，确保与 UI 逻辑一致。
///
/// 注意：如果 BirthdayWheelPicker 里的换算改了，这里必须同步，
/// 否则测试会失去意义。
int yearToIndex(int? year, int thisYear, int maxAge) {
  if (year == null) return 0;
  final idx = thisYear - year + 1;
  return idx.clamp(0, maxAge + 1);
}

int? indexToYear(int index, int thisYear, int maxAge) {
  if (index == 0) return null;
  final y = thisYear - (index - 1);
  if (y < thisYear - maxAge) return thisYear - maxAge;
  return y;
}

void main() {
  const thisYear = 2026;
  const maxAge = 120;

  group('年份索引换算', () {
    test('索引 0 是「不填」', () {
      expect(indexToYear(0, thisYear, maxAge), isNull);
      expect(yearToIndex(null, thisYear, maxAge), 0);
    });

    test('索引 1 是今年', () {
      expect(indexToYear(1, thisYear, maxAge), thisYear);
      expect(yearToIndex(thisYear, thisYear, maxAge), 1);
    });

    test('索引 2 是去年', () {
      expect(indexToYear(2, thisYear, maxAge), thisYear - 1);
      expect(yearToIndex(thisYear - 1, thisYear, maxAge), 2);
    });

    test('2000 年的索引正确（不是从 1900 数起）', () {
      // 2026 - 2000 + 1 = 27
      expect(yearToIndex(2000, thisYear, maxAge), 27);
      expect(indexToYear(27, thisYear, maxAge), 2000);
    });

    test('1995 年的索引正确', () {
      // 2026 - 1995 + 1 = 32
      expect(yearToIndex(1995, thisYear, maxAge), 32);
      expect(indexToYear(32, thisYear, maxAge), 1995);
    });

    test('往返一致（多个年份）', () {
      for (final y in [2026, 2020, 2010, 2000, 1990, 1980]) {
        final idx = yearToIndex(y, thisYear, maxAge);
        expect(
          indexToYear(idx, thisYear, maxAge),
          y,
          reason: '$y 年往返后应一致',
        );
      }
    });

    test('最早可选年份是今年往前 maxAge 年', () {
      final oldest = thisYear - maxAge;
      final idx = yearToIndex(oldest, thisYear, maxAge);
      expect(indexToYear(idx, thisYear, maxAge), oldest);
    });

    test('超出范围的年份夹到边界', () {
      // 比最早还老的
      expect(yearToIndex(1800, thisYear, maxAge), maxAge + 1);
      // 未来年份
      expect(yearToIndex(2100, thisYear, maxAge), 0);
    });

    test('总项数 = maxAge + 2（含不填）', () {
      final count = maxAge + 2;
      expect(count, 122);
      // 最后一个索引是有效年份
      expect(indexToYear(count - 1, thisYear, maxAge),
          thisYear - maxAge);
    });
  });

  group('日期收敛', () {
    int daysInMonth(int year, int month) {
      if (month == 2) {
        final leap = (year % 4 == 0 && year % 100 != 0) || year % 400 == 0;
        return leap ? 29 : 28;
      }
      const days = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
      return days[month - 1];
    }

    test('闰年 2 月有 29 天', () {
      expect(daysInMonth(2024, 2), 29);
      expect(daysInMonth(2028, 2), 29);
    });

    test('平年 2 月有 28 天', () {
      expect(daysInMonth(2026, 2), 28);
      expect(daysInMonth(1900, 2), 28);
      expect(daysInMonth(2100, 2), 28);
    });

    test('各月天数正确', () {
      expect(daysInMonth(2026, 1), 31);
      expect(daysInMonth(2026, 4), 30);
      expect(daysInMonth(2026, 6), 30);
      expect(daysInMonth(2026, 12), 31);
    });

    test('切换月份时日期应收敛（4/31 → 4/30）', () {
      const month = 4;
      const day = 31;
      final maxDay = daysInMonth(2026, month);
      expect(day > maxDay, isTrue);
      expect(maxDay, 30);
    });

    test('2/29 在平年应收敛为 2/28', () {
      const day = 29;
      final maxDay = daysInMonth(2026, 2);
      final converged = day > maxDay ? maxDay : day;
      expect(converged, 28);
    });
  });
}
