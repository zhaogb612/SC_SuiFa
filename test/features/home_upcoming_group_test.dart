/// 首页「最近 7 天」分组测试。
///
/// ═══════════════════════════════════════════════════════════════
///  守护什么
/// ═══════════════════════════════════════════════════════════════
///
/// 用户要求：「生日在最近 7 天内单独分一组，
///            用横线隔出来，让它突出一点」。
///
/// 分组规则：
///   0 天       → 今日卡片（Another 组件），不进任何列表
///   1–7 天     → 「最近 7 天」组
///   8 天以上   → 「全部」组
///
/// 这里测的是**分组边界**，因为差一天用户就能看出来。
library;

import 'package:flutter_test/flutter_test.dart';

/// 复刻首页的分组判定，确保与 UI 逻辑一致。
///
/// 注意：如果 HomePage 里的判定改了，这个函数必须同步改，
/// 否则测试会失去意义。
({List<int> upcoming, List<int> later}) groupByDays(List<int> days) {
  final upcoming = <int>[];
  final later = <int>[];

  for (final d in days) {
    // 0 天 = 今天，已由 TodayStarCard 单独展示，不进列表
    if (d == 0) continue;

    if (d >= 1 && d <= 7) {
      upcoming.add(d);
    } else {
      later.add(d);
    }
  }

  return (upcoming: upcoming, later: later);
}

void main() {
  group('最近 7 天分组', () {
    test('1–7 天进入 upcoming', () {
      final r = groupByDays([1, 2, 3, 4, 5, 6, 7]);
      expect(r.upcoming, [1, 2, 3, 4, 5, 6, 7]);
      expect(r.later, isEmpty);
    });

    test('8 天及以上进入 later', () {
      final r = groupByDays([8, 9, 30, 100, 200]);
      expect(r.upcoming, isEmpty);
      expect(r.later, [8, 9, 30, 100, 200]);
    });

    test('0 天（今天）不进入任何列表', () {
      // 今日寿星由 TodayStarCard 单独展示，
      // 再列一次是重复
      final r = groupByDays([0]);
      expect(
        r.upcoming,
        isEmpty,
        reason: '今天的寿星不该出现在「最近 7 天」里',
      );
      expect(r.later, isEmpty);
    });

    test('边界：7 在组内，8 在组外', () {
      final r = groupByDays([7, 8]);
      expect(r.upcoming, [7]);
      expect(r.later, [8]);
    });

    test('混合场景分组正确', () {
      final r = groupByDays([0, 1, 3, 7, 8, 30]);
      expect(r.upcoming, [1, 3, 7]);
      expect(r.later, [8, 30]);
    });

    test('空列表不报错', () {
      final r = groupByDays([]);
      expect(r.upcoming, isEmpty);
      expect(r.later, isEmpty);
    });

    test('全是最近 7 天时 later 为空', () {
      final r = groupByDays([2, 5, 6]);
      expect(r.upcoming.length, 3);
      expect(r.later, isEmpty);
    });

    test('全在 7 天外时 upcoming 为空', () {
      final r = groupByDays([15, 60, 180]);
      expect(r.upcoming, isEmpty);
      expect(r.later.length, 3);
    });
  });
}
