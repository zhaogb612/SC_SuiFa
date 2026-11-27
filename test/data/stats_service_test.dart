/// 统计服务测试。
///
/// ═══════════════════════════════════════════════════════════════
///  为什么值得测
/// ═══════════════════════════════════════════════════════════════
///
/// 统计是纯计算，最容易出现「差一」错误：
/// · 平均年龄是不是把没填年份的也算进去了
/// · 连续天数判断时，今天没写但昨天写了，算不算断
/// · 完成率在 0 条时会不会除以零
///
/// 这些错误在界面上看不出来（数字看着都合理），
/// 所以必须用测试固定住预期。
library;

import 'package:birthday_book/data/services/stats_service.dart';
import 'package:birthday_book/domain/models/diary_entry.dart';
import 'package:birthday_book/domain/models/memo.dart';
import 'package:birthday_book/domain/models/person.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const service = StatsService();

  /// 造一个人物。
  Person makePerson({
    int id = 1,
    String name = '测试',
    PersonKind kind = PersonKind.anime,
    int month = 3,
    int day = 24,
    int? year,
    bool favorite = false,
    String? avatarPath,
  }) {
    return Person(
      id: id,
      kind: kind,
      displayName: name,
      birthMonth: month,
      birthDay: day,
      birthYear: year,
      isFavorite: favorite,
      avatarPath: avatarPath,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
  }

  group('生日统计', () {
    test('空列表不报错', () {
      final s = service.computeBirthday([]);
      expect(s.total, 0);
      expect(s.isEmpty, isTrue);
      expect(s.byMonth, isEmpty);
      expect(s.avgAge, isNull);
      expect(s.mostCrowdedDay, isEmpty);
    });

    test('类型分类正确', () {
      final s = service.computeBirthday([
        makePerson(id: 1, kind: PersonKind.anime),
        makePerson(id: 2, kind: PersonKind.anime),
        makePerson(id: 3, kind: PersonKind.real),
      ]);
      expect(s.animeCount, 2);
      expect(s.realCount, 1);
      expect(s.total, 3);
    });

    test('年份统计：填了与没填', () {
      final s = service.computeBirthday([
        makePerson(id: 1, year: 2000),
        makePerson(id: 2, year: 1995),
        makePerson(id: 3),
      ]);
      expect(s.withYear, 2);
      expect(s.withoutYear, 1);
    });

    test('平均年龄只算填了年份的', () {
      // 2000 年出生，2026 年时约 26 岁
      final s = service.computeBirthday([
        makePerson(id: 1, year: 2000, month: 1, day: 1),
        makePerson(id: 2, year: 2000, month: 1, day: 2),
        makePerson(id: 3), // 无年份，不应计入
      ]);
      expect(s.avgAge, isNotNull);
      // 两个都约 26 岁，平均也在 25–27 之间
      expect(s.avgAge!, greaterThan(24));
      expect(s.avgAge!, lessThan(28));
    });

    test('异常年份被过滤（不算进平均年龄）', () {
      final now = DateTime.now().year;
      final s = service.computeBirthday([
        makePerson(id: 1, year: now + 50), // 未来年份
        makePerson(id: 2, year: 1800), // 太老
        makePerson(id: 3, year: now - 30, month: 1, day: 1), // 正常
      ]);
      expect(s.withYear, 3);
      // 平均年龄只含正常那条
      expect(s.avgAge, isNotNull);
      expect(s.avgAge!, lessThan(100));
    });

    test('月份分布只含有人的月份', () {
      final s = service.computeBirthday([
        makePerson(id: 1, month: 3),
        makePerson(id: 2, month: 3),
        makePerson(id: 3, month: 8),
      ]);
      expect(s.byMonth.length, 2);
      expect(s.byMonth[0].month, 3);
      expect(s.byMonth[0].count, 2);
      expect(s.byMonth[1].month, 8);
      expect(s.byMonth[1].count, 1);
      // 峰值月份
      expect(s.peakMonth!.month, 3);
    });

    test('同一天多人时能找出最拥挤的一天', () {
      final s = service.computeBirthday([
        makePerson(id: 1, month: 3, day: 24),
        makePerson(id: 2, month: 3, day: 24),
        makePerson(id: 3, month: 3, day: 24),
        makePerson(id: 4, month: 5, day: 1),
      ]);
      expect(s.mostCrowdedCount, 3);
      expect(s.mostCrowdedDay, '3 月 24 日');
      expect(s.distinctDays, 2);
    });

    test('收藏与头像统计', () {
      final s = service.computeBirthday([
        makePerson(id: 1, favorite: true, avatarPath: '/a.jpg'),
        makePerson(id: 2, avatarPath: '/b.jpg'),
        makePerson(id: 3),
      ]);
      expect(s.favoriteCount, 1);
      expect(s.withAvatar, 2);
    });
  });

  group('日记统计', () {
    DiaryEntry makeDiary({
      int id = 1,
      DateTime? date,
      String content = '内容',
      DiaryMood? mood,
    }) {
      final d = date ?? DateTime(2026, 3, 24);
      return DiaryEntry(
        id: id,
        entryDate: d,
        content: content,
        mood: mood,
        createdAt: d,
        updatedAt: d,
      );
    }

    test('空列表不报错', () {
      final s = service.computeDiary([]);
      expect(s.total, 0);
      expect(s.isEmpty, isTrue);
      expect(s.avgChars, 0);
      expect(s.currentStreak, 0);
    });

    test('总字数与最长一篇', () {
      final s = service.computeDiary([
        makeDiary(id: 1, content: 'a' * 10),
        makeDiary(id: 2, content: 'b' * 50),
      ]);
      expect(s.totalChars, 60);
      expect(s.longestChars, 50);
      expect(s.avgChars, 30);
    });

    test('本月与今年统计', () {
      final now = DateTime.now();
      final s = service.computeDiary([
        makeDiary(id: 1, date: now),
        makeDiary(id: 2, date: DateTime(now.year, 1, 1)),
        makeDiary(id: 3, date: DateTime(now.year - 2, 5, 1)),
      ], now: now);
      expect(s.thisMonth, 1);
      expect(s.thisYear, 2);
      expect(s.total, 3);
    });

    test('心情分布', () {
      final s = service.computeDiary([
        makeDiary(id: 1, mood: DiaryMood.happy),
        makeDiary(id: 2, mood: DiaryMood.happy),
        makeDiary(id: 3, mood: DiaryMood.calm),
      ]);
      expect(s.moodCounts[DiaryMood.happy], 2);
      expect(s.moodCounts[DiaryMood.calm], 1);
    });

    test('连续天数：今天写了', () {
      final today = DateTime(2026, 3, 24);
      final s = service.computeDiary([
        makeDiary(id: 1, date: today),
        makeDiary(id: 2, date: DateTime(2026, 3, 23)),
        makeDiary(id: 3, date: DateTime(2026, 3, 22)),
      ], now: today);
      expect(s.currentStreak, 3);
    });

    test('连续天数：今天没写但昨天写了，不算断', () {
      final today = DateTime(2026, 3, 24);
      final s = service.computeDiary([
        makeDiary(id: 1, date: DateTime(2026, 3, 23)),
        makeDiary(id: 2, date: DateTime(2026, 3, 22)),
      ], now: today);
      expect(
        s.currentStreak,
        2,
        reason: '今天还没写不应立刻清零，从昨天起算',
      );
    });

    test('连续天数：断了一天就归零', () {
      final today = DateTime(2026, 3, 24);
      final s = service.computeDiary([
        makeDiary(id: 1, date: DateTime(2026, 3, 20)),
      ], now: today);
      expect(s.currentStreak, 0);
    });

    test('同日多篇不重复计算天数', () {
      final today = DateTime(2026, 3, 24);
      final s = service.computeDiary([
        makeDiary(id: 1, date: today),
        makeDiary(id: 2, date: today),
        makeDiary(id: 3, date: today),
      ], now: today);
      expect(s.activeDays, 1);
      expect(s.currentStreak, 1);
    });

    test('首末篇日期正确', () {
      final s = service.computeDiary([
        makeDiary(id: 2, date: DateTime(2026, 5, 1)),
        makeDiary(id: 1, date: DateTime(2026, 1, 1)),
        makeDiary(id: 3, date: DateTime(2026, 3, 1)),
      ]);
      expect(s.firstEntry!.month, 1);
      expect(s.lastEntry!.month, 5);
    });
  });

  group('备忘录统计', () {
    Memo makeMemo({
      int id = 1,
      bool done = false,
      bool pinned = false,
      DateTime? remindAt,
      DateTime? updatedAt,
    }) {
      return Memo(
        id: id,
        content: '待办',
        isDone: done,
        isPinned: pinned,
        remindAt: remindAt,
        createdAt: DateTime(2026, 1, 1),
        updatedAt: updatedAt ?? DateTime(2026, 1, 1),
      );
    }

    test('空列表不报错', () {
      final s = service.computeMemo([]);
      expect(s.total, 0);
      // 空时完成率是 0，不能除零
      expect(s.doneRate, 0);
    });

    test('完成与待办分类', () {
      final s = service.computeMemo([
        makeMemo(id: 1, done: true),
        makeMemo(id: 2, done: true),
        makeMemo(id: 3),
      ]);
      expect(s.done, 2);
      expect(s.pending, 1);
      expect(s.doneRate, closeTo(2 / 3, 0.01));
    });

    test('置顶与提醒计数', () {
      final s = service.computeMemo([
        makeMemo(id: 1, pinned: true),
        makeMemo(id: 2, remindAt: DateTime(2026, 12, 1)),
        makeMemo(id: 3),
      ]);
      expect(s.pinned, 1);
      expect(s.withReminder, 1);
    });

    test('过期统计不含已完成', () {
      final s = service.computeMemo([
        makeMemo(
          id: 1,
          remindAt: DateTime(2020, 1, 1), // 过去
          done: false,
        ),
        makeMemo(
          id: 2,
          remindAt: DateTime(2020, 1, 1),
          done: true, // 已完成不算过期
        ),
      ]);
      expect(s.overdue, 1);
    });
  });

  group('星座计算', () {
    test('边界日期正确', () {
      // 白羊座 3/21 - 4/19
      expect(StatsService.zodiacOf(3, 20), '双鱼座');
      expect(StatsService.zodiacOf(3, 21), '白羊座');
      expect(StatsService.zodiacOf(4, 19), '白羊座');
      expect(StatsService.zodiacOf(4, 20), '金牛座');
    });

    test('一月一日是摩羯座', () {
      expect(StatsService.zodiacOf(1, 1), '摩羯座');
    });

    test('十二月末是射手座', () {
      expect(StatsService.zodiacOf(12, 21), '射手座');
      expect(StatsService.zodiacOf(12, 22), '摩羯座');
    });

    test('非法月份返回空', () {
      expect(StatsService.zodiacOf(0, 1), isEmpty);
      expect(StatsService.zodiacOf(13, 1), isEmpty);
    });
  });
}
