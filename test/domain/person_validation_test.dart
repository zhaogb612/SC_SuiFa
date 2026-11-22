/// 数据合法性校验的测试。
///
/// 覆盖两个真实发生过的 bug：
/// 1. 生日为 0 的记录被存入数据库（首页显示「0 月 0 日」）
/// 2. 备份恢复时把非法记录也导进来
library;

import 'package:birthday_book/domain/models/person.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Person.isValidDate', () {
    test('正常日期合法', () {
      expect(Person.isValidDate(1, 1), isTrue);
      expect(Person.isValidDate(12, 31), isTrue);
      expect(Person.isValidDate(6, 15), isTrue);
      expect(Person.isValidDate(2, 29), isTrue, reason: '闰日应合法');
    });

    test('月份为 0 或超界时非法', () {
      expect(Person.isValidDate(0, 1), isFalse, reason: '这是曾经的 bug');
      expect(Person.isValidDate(13, 1), isFalse);
      expect(Person.isValidDate(-1, 1), isFalse);
    });

    test('日期为 0 或超界时非法', () {
      expect(Person.isValidDate(1, 0), isFalse, reason: '这是曾经的 bug');
      expect(Person.isValidDate(1, 32), isFalse);
    });

    test('各月天数正确', () {
      // 31 天的月
      for (final m in [1, 3, 5, 7, 8, 10, 12]) {
        expect(Person.isValidDate(m, 31), isTrue, reason: '$m 月应有 31 天');
        expect(Person.isValidDate(m, 32), isFalse);
      }
      // 30 天的月
      for (final m in [4, 6, 9, 11]) {
        expect(Person.isValidDate(m, 30), isTrue, reason: '$m 月应有 30 天');
        expect(Person.isValidDate(m, 31), isFalse, reason: '$m 月没有 31 日');
      }
      // 2 月按 29 天（闰年）
      expect(Person.isValidDate(2, 29), isTrue);
      expect(Person.isValidDate(2, 30), isFalse);
    });

    test('Bangumi 真实出现过的脏数据被拒绝', () {
      // 实测见过「路克·冯·法布雷」生日为 13/48
      expect(Person.isValidDate(13, 48), isFalse);
    });
  });

  group('Person 构造断言', () {
    test('合法生日可以构造', () {
      final p = Person(
        id: 1,
        kind: PersonKind.anime,
        displayName: '雷姆',
        birthMonth: 2,
        birthDay: 2,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      expect(p.birthdayLabel, '2 月 2 日');
    });

    test('月份为 0 时构造失败', () {
      expect(
        () => Person(
          id: 1,
          kind: PersonKind.anime,
          displayName: '坏数据',
          birthMonth: 0,
          birthDay: 1,
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        ),
        throwsA(isA<AssertionError>()),
      );
    });

    test('日期为 0 时构造失败', () {
      expect(
        () => Person(
          id: 1,
          kind: PersonKind.anime,
          displayName: '坏数据',
          birthMonth: 1,
          birthDay: 0,
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        ),
        throwsA(isA<AssertionError>()),
      );
    });

    test('月份超界时构造失败', () {
      expect(
        () => Person(
          id: 1,
          kind: PersonKind.anime,
          displayName: '坏数据',
          birthMonth: 13,
          birthDay: 1,
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        ),
        throwsA(isA<AssertionError>()),
      );
    });
  });
}
