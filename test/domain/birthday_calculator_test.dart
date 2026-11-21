/// [BirthdayCalculator] 的单元测试。
///
/// 覆盖 `docs/05-提醒系统.md` §8.1 列出的全部边界条件。
/// 这是项目中最重要的测试文件之一——生日计算错误会直接导致
/// 提醒在错误的日子触发或完全不触发。
library;

import 'package:birthday_book/core/utils/birthday_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('isLeapYear', () {
    test('普通闰年能被 4 整除', () {
      expect(BirthdayCalculator.isLeapYear(2024), isTrue);
      expect(BirthdayCalculator.isLeapYear(2020), isTrue);
    });

    test('整百年不被 4 整除规则排除（1900 非闰年）', () {
      expect(BirthdayCalculator.isLeapYear(1900), isFalse);
      expect(BirthdayCalculator.isLeapYear(2100), isFalse);
    });

    test('能被 400 整除的整百年是闰年（2000 是闰年）', () {
      expect(BirthdayCalculator.isLeapYear(2000), isTrue);
      expect(BirthdayCalculator.isLeapYear(1600), isTrue);
    });

    test('平年', () {
      expect(BirthdayCalculator.isLeapYear(2023), isFalse);
      expect(BirthdayCalculator.isLeapYear(2025), isFalse);
    });
  });

  group('resolveBirthday', () {
    test('普通日期正常返回', () {
      final result = BirthdayCalculator.resolveBirthday(2026, 3, 15);
      expect(result, DateTime(2026, 3, 15));
    });

    test('闰年的 2 月 29 日正常返回', () {
      final result = BirthdayCalculator.resolveBirthday(2024, 2, 29);
      expect(result, DateTime(2024, 2, 29));
    });

    test('平年的 2 月 29 日回退到 2 月 28 日', () {
      final result = BirthdayCalculator.resolveBirthday(2025, 2, 29);
      expect(result, DateTime(2025, 2, 28));
    });

    test('月份非法时抛异常', () {
      expect(
        () => BirthdayCalculator.resolveBirthday(2026, 13, 1),
        throwsArgumentError,
      );
      expect(
        () => BirthdayCalculator.resolveBirthday(2026, 0, 1),
        throwsArgumentError,
      );
    });

    test('日期非法时抛异常', () {
      expect(
        () => BirthdayCalculator.resolveBirthday(2026, 4, 31),
        throwsArgumentError,
        reason: '4 月只有 30 天',
      );
      expect(
        () => BirthdayCalculator.resolveBirthday(2026, 2, 30),
        throwsArgumentError,
      );
    });
  });

  group('daysUntil', () {
    test('普通情况：3/15 到 4/1 是 17 天', () {
      final now = DateTime(2026, 3, 15);
      expect(
        BirthdayCalculator.daysUntil(month: 4, day: 1, now: now),
        17,
      );
    });

    test('当天返回 0', () {
      final now = DateTime(2026, 3, 24);
      expect(
        BirthdayCalculator.daysUntil(month: 3, day: 24, now: now),
        0,
      );
    });

    test('明天返回 1', () {
      final now = DateTime(2026, 3, 24);
      expect(
        BirthdayCalculator.daysUntil(month: 3, day: 25, now: now),
        1,
      );
    });

    test('昨天返回 364（非闰年区间，看明年）', () {
      final now = DateTime(2026, 3, 25);
      // 2026-03-25 → 2027-03-24，中间不含 2/29，共 364 天。
      // 注意：一年不总是 365 天，跨过闰日才是 366、不跨闰日是 365、
      //       而恰好少一天时是 364。此处经 Python date 独立验算确认。
      expect(
        BirthdayCalculator.daysUntil(month: 3, day: 24, now: now),
        364,
      );
    });

    test('跨年：12/30 到 1/2 是 3 天', () {
      final now = DateTime(2026, 12, 30);
      expect(
        BirthdayCalculator.daysUntil(month: 1, day: 2, now: now),
        3,
      );
    });

    test('年末边界：12/31 到 1/1 是 1 天', () {
      final now = DateTime(2026, 12, 31);
      expect(
        BirthdayCalculator.daysUntil(month: 1, day: 1, now: now),
        1,
      );
    });

    test('闰年 2/29 生日：2024-02-01 距 2/29 是 28 天', () {
      final now = DateTime(2024, 2, 1);
      expect(
        BirthdayCalculator.daysUntil(month: 2, day: 29, now: now),
        28,
      );
    });

    test('平年 2/29 生日回退：2025-02-01 距 2/28 是 27 天', () {
      final now = DateTime(2025, 2, 1);
      expect(
        BirthdayCalculator.daysUntil(month: 2, day: 29, now: now),
        27,
        reason: '平年应按 2/28 计算',
      );
    });

    test('平年 2/29 生日当天返回 0', () {
      final now = DateTime(2025, 2, 28);
      expect(
        BirthdayCalculator.daysUntil(month: 2, day: 29, now: now),
        0,
      );
    });

    test('闰年 2/29 生日当天返回 0', () {
      final now = DateTime(2024, 2, 29);
      expect(
        BirthdayCalculator.daysUntil(month: 2, day: 29, now: now),
        0,
      );
    });

    test('传入带时分秒的时间也能正确计算', () {
      final now = DateTime(2026, 3, 15, 23, 59, 59);
      expect(
        BirthdayCalculator.daysUntil(month: 3, day: 16, now: now),
        1,
        reason: '必须先归一化到零点，否则会少算一天',
      );
    });

    test('闰年 3/1 到次年 2/29 生日（平年回退 2/28）是 364 天', () {
      final now = DateTime(2024, 3, 1);
      // 2025 是平年，2/29 生日回退到 2/28。
      // 2024-03-01 → 2025-02-28，共 364 天（经 Python date 独立验算）。
      expect(
        BirthdayCalculator.daysUntil(month: 2, day: 29, now: now),
        364,
      );
    });
  });

  group('isToday', () {
    test('当天为 true', () {
      expect(
        BirthdayCalculator.isToday(
          month: 3,
          day: 24,
          now: DateTime(2026, 3, 24),
        ),
        isTrue,
      );
    });

    test('非当天为 false', () {
      expect(
        BirthdayCalculator.isToday(
          month: 3,
          day: 24,
          now: DateTime(2026, 3, 25),
        ),
        isFalse,
      );
    });
  });

  group('nextBirthday', () {
    test('返回今年尚未到来的生日', () {
      final result = BirthdayCalculator.nextBirthday(
        month: 12,
        day: 25,
        now: DateTime(2026, 3, 15),
      );
      expect(result, DateTime(2026, 12, 25));
    });

    test('今年已过则返回明年的', () {
      final result = BirthdayCalculator.nextBirthday(
        month: 1,
        day: 10,
        now: DateTime(2026, 3, 15),
      );
      expect(result, DateTime(2027, 1, 10));
    });
  });

  group('ageInYear', () {
    test('生日已过的当年年龄', () {
      final age = BirthdayCalculator.ageInYear(
        birthYear: 1990,
        birthMonth: 1,
        birthDay: 1,
        now: DateTime(2026, 3, 15),
      );
      expect(age, 36);
    });

    test('生日未到的当年年龄', () {
      final age = BirthdayCalculator.ageInYear(
        birthYear: 1990,
        birthMonth: 12,
        birthDay: 31,
        now: DateTime(2026, 3, 15),
      );
      expect(age, 35);
    });

    test('生日当天的年龄', () {
      final age = BirthdayCalculator.ageInYear(
        birthYear: 1990,
        birthMonth: 3,
        birthDay: 15,
        now: DateTime(2026, 3, 15),
      );
      expect(age, 36);
    });
  });

  group('zodiacSign', () {
    test('水瓶座', () {
      expect(BirthdayCalculator.zodiacSign(2, 2), '水瓶座');
    });

    test('摩羯座（跨年边界）', () {
      expect(BirthdayCalculator.zodiacSign(1, 10), '摩羯座');
    });

    test('双鱼座', () {
      expect(BirthdayCalculator.zodiacSign(3, 5), '双鱼座');
    });

    test('白羊座边界日', () {
      expect(BirthdayCalculator.zodiacSign(3, 21), '白羊座');
      expect(BirthdayCalculator.zodiacSign(3, 20), '双鱼座');
    });
  });

  group('dateOnly', () {
    test('剥离时间部分', () {
      final result = BirthdayCalculator.dateOnly(
        DateTime(2026, 3, 15, 23, 45, 30),
      );
      expect(result, DateTime(2026, 3, 15));
    });
  });
}
