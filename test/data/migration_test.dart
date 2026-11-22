/// 数据库迁移与字段持久化测试。
///
/// 覆盖一个真实发生过的 bug：`birth_year` 列缺失，
/// 导致用户填的年份写入时被静默丢弃。
library;

import 'package:birthday_book/data/database/app_database.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;

  /// 测试用时间戳（表中时间列存毫秒数）。
  final ts = DateTime(2026).millisecondsSinceEpoch;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  group('birthYear 持久化', () {
    test('写入年份后能读出来', () async {
      final id = await db.into(db.persons).insert(
            PersonsCompanion.insert(
              kind: 'real',
              displayName: '妈妈',
              birthMonth: 3,
              birthDay: 24,
              birthYear: const Value(1968),
              createdAt: ts,
              updatedAt: ts,
            ),
          );

      final row = await (db.select(db.persons)
            ..where((t) => t.id.equals(id)))
          .getSingle();

      expect(
        row.birthYear,
        1968,
        reason: 'birthYear 必须真正落盘——'
            '曾经因为没有这一列，值被静默丢弃',
      );
    });

    test('年份可以为空（动漫角色）', () async {
      final id = await db.into(db.persons).insert(
            PersonsCompanion.insert(
              kind: 'anime',
              displayName: '雷姆',
              birthMonth: 2,
              birthDay: 2,
              createdAt: ts,
              updatedAt: ts,
            ),
          );

      final row = await (db.select(db.persons)
            ..where((t) => t.id.equals(id)))
          .getSingle();

      expect(row.birthYear, isNull);
    });

    test('更新年份生效', () async {
      final id = await db.into(db.persons).insert(
            PersonsCompanion.insert(
              kind: 'real',
              displayName: '朋友',
              birthMonth: 6,
              birthDay: 15,
              createdAt: ts,
              updatedAt: ts,
            ),
          );

      await (db.update(db.persons)..where((t) => t.id.equals(id))).write(
        PersonsCompanion(
          birthYear: const Value(2000),
          updatedAt: Value(ts),
        ),
      );

      final row = await (db.select(db.persons)
            ..where((t) => t.id.equals(id)))
          .getSingle();

      expect(row.birthYear, 2000);
    });
  });

  group('schema 版本', () {
    test('当前版本号至少为 2（新增 birth_year 后）', () {
      expect(kSchemaVersion, greaterThanOrEqualTo(2));
    });
  });

  group('字段完整性往返', () {
    test('月、日、年三个字段都能完整存取', () async {
      final id = await db.into(db.persons).insert(
            PersonsCompanion.insert(
              kind: 'real',
              displayName: '测试',
              birthMonth: 12,
              birthDay: 31,
              birthYear: const Value(1999),
              createdAt: ts,
              updatedAt: ts,
            ),
          );

      final row = await (db.select(db.persons)
            ..where((t) => t.id.equals(id)))
          .getSingle();

      expect(row.birthMonth, 12);
      expect(row.birthDay, 31);
      expect(row.birthYear, 1999);
    });
  });
}
