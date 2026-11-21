/// [BirthdayCountdown] 与 [DateCodec]/[AliasCodec] 的单元测试。
library;

import 'package:birthday_book/data/database/mappers.dart';
import 'package:birthday_book/domain/models/birthday_countdown.dart';
import 'package:birthday_book/domain/models/person.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BirthdayCountdown', () {
    test('今天', () {
      final c = BirthdayCountdown.fromDays(0);
      expect(c.isToday, isTrue);
      expect(c.proximity, BirthdayProximity.today);
      expect(c.headline, '今天生日');
      expect(c.headlineFor('妈妈'), '今天是 妈妈 的生日');
      expect(c.body, '别忘了送上祝福');
    });

    test('明天', () {
      final c = BirthdayCountdown.fromDays(1);
      expect(c.isToday, isFalse);
      expect(c.proximity, BirthdayProximity.tomorrow);
      expect(c.headline, '明天生日');
      expect(c.headlineFor('妈妈'), '明天是 妈妈 的生日');
    });

    test('还有 N 天', () {
      final c = BirthdayCountdown.fromDays(12);
      expect(c.proximity, BirthdayProximity.upcoming);
      expect(c.headline, '还有 12 天');
      expect(c.headlineFor('雷姆'), '还有 12 天是 雷姆 的生日');
      expect(c.body, '距离生日还有 12 天');
    });

    test('较远', () {
      final c = BirthdayCountdown.fromDays(100);
      expect(c.proximity, BirthdayProximity.distant);
    });

    test('自定义较远阈值', () {
      final c = BirthdayCountdown.fromDays(20, distantThreshold: 10);
      expect(c.proximity, BirthdayProximity.distant);
    });

    test('7 天内标记', () {
      expect(BirthdayCountdown.fromDays(7).isWithinWeek, isTrue);
      expect(BirthdayCountdown.fromDays(8).isWithinWeek, isFalse);
      expect(BirthdayCountdown.fromDays(0).isWithinWeek, isTrue);
    });

    test('负数天数抛异常', () {
      expect(
        () => BirthdayCountdown.fromDays(-1),
        throwsArgumentError,
      );
    });

    test('相等性', () {
      expect(
        BirthdayCountdown.fromDays(5),
        BirthdayCountdown.fromDays(5),
      );
    });
  });

  group('DateCodec', () {
    test('编码补零', () {
      expect(
        DateCodec.toDateString(DateTime(2026, 1, 5)),
        '2026-01-05',
      );
      expect(
        DateCodec.toDateString(DateTime(2026, 12, 31)),
        '2026-12-31',
      );
    });

    test('解码', () {
      expect(
        DateCodec.fromDateString('2026-01-05'),
        DateTime(2026, 1, 5),
      );
    });

    test('编解码往返一致', () {
      final original = DateTime(2026, 3, 24);
      final encoded = DateCodec.toDateString(original);
      expect(DateCodec.fromDateString(encoded), original);
    });

    test('字典序等于时间序', () {
      final dates = [
        DateTime(2025, 12, 31),
        DateTime(2026, 1, 1),
        DateTime(2026, 2, 10),
        DateTime(2026, 10, 1),
      ];
      final strings = dates.map(DateCodec.toDateString).toList();
      final sorted = [...strings]..sort();
      expect(sorted, strings, reason: '字符串排序应与时间顺序一致');
    });

    test('非法格式抛 FormatException', () {
      expect(
        () => DateCodec.fromDateString('2026/01/05'),
        throwsFormatException,
      );
      expect(
        () => DateCodec.fromDateString('2026-01'),
        throwsFormatException,
      );
      expect(
        () => DateCodec.fromDateString('abc-de-fg'),
        throwsFormatException,
      );
    });

    test('epoch 毫秒往返', () {
      final dt = DateTime(2026, 3, 24, 15, 30);
      final ms = DateCodec.toEpochMs(dt);
      expect(DateCodec.fromEpochMs(ms), dt);
    });
  });

  group('AliasCodec', () {
    test('编码简单列表', () {
      expect(AliasCodec.toDb(['Rem', '蕾姆']), '["Rem","蕾姆"]');
    });

    test('空列表返回 null', () {
      expect(AliasCodec.toDb([]), isNull);
      expect(AliasCodec.toDb(['', '  ']), isNull);
    });

    test('解码', () {
      expect(
        AliasCodec.fromDb('["Rem","蕾姆"]'),
        ['Rem', '蕾姆'],
      );
    });

    test('编解码往返', () {
      const original = ['Rem', '蕾姆', 'レム'];
      final encoded = AliasCodec.toDb(original);
      expect(AliasCodec.fromDb(encoded), original);
    });

    test('含引号的别名被正确转义', () {
      const tricky = ['Say "hi"', r'back\slash'];
      final encoded = AliasCodec.toDb(tricky);
      expect(AliasCodec.fromDb(encoded), tricky);
    });

    test('脏数据返回空列表而不抛异常', () {
      expect(AliasCodec.fromDb(null), isEmpty);
      expect(AliasCodec.fromDb(''), isEmpty);
      expect(AliasCodec.fromDb('not-json'), isEmpty);
      expect(AliasCodec.fromDb('[unclosed'), isEmpty);
    });
  });

  group('EnumCodec', () {
    test('PersonKind 往返', () {
      expect(
        EnumCodec.personKindFromDb(EnumCodec.personKindToDb(PersonKind.anime)),
        PersonKind.anime,
      );
      expect(
        EnumCodec.personKindFromDb(EnumCodec.personKindToDb(PersonKind.real)),
        PersonKind.real,
      );
    });

    test('未知值回退', () {
      expect(EnumCodec.personKindFromDb('unknown'), PersonKind.real);
      expect(EnumCodec.personKindFromDb(null), PersonKind.real);
      expect(EnumCodec.personSourceFromDb('unknown'), PersonSource.manual);
    });
  });
}
