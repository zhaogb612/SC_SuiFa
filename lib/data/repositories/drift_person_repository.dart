/// 基于 drift 的人物仓储实现。
///
/// 这是真正落盘的实现，替换掉 `InMemoryPersonRepository`。
/// 二者实现同一接口，UI 层无需任何改动。
///
/// 表结构与索引见 `docs/09-数据模型.md`。
library;

import 'package:drift/drift.dart';

import '../../core/utils/birthday_calculator.dart';
import '../../domain/models/person.dart';
import '../../domain/models/reminder_rule.dart';
import '../database/app_database.dart';
import '../database/mappers.dart';
import 'person_repository.dart';

/// drift 实现的人物仓储。
class DriftPersonRepository implements PersonRepository {
  /// 创建仓储。
  ///
  /// [clock] 仅供测试注入。
  DriftPersonRepository(this._db, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final AppDatabase _db;
  final DateTime Function() _clock;

  // ────────────────────────────────────────────────────────────
  //  查询
  // ────────────────────────────────────────────────────────────

  @override
  Stream<List<Person>> watchAll() {
    // 排序在内存中做：drift 无法直接按「距下次生日的天数」排序，
    // 因为那依赖当前日期。数据量在数百条级别，内存排序开销可忽略。
    return _db.select(_db.persons).watch().map(_sorted);
  }

  @override
  Stream<List<Person>> watchToday() {
    return watchAll().map(
      (list) => list
          .where((p) => BirthdayCalculator.isToday(
                month: p.birthMonth,
                day: p.birthDay,
                now: _clock(),
              ))
          .toList(),
    );
  }

  @override
  Future<Person?> findById(int id) async {
    final row = await (_db.select(_db.persons)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    return row == null ? null : _toDomain(row);
  }

  @override
  Future<List<Person>> search(String keyword) async {
    final key = keyword.trim().toLowerCase();
    if (key.isEmpty) return const [];

    final rows = await _db.select(_db.persons).get();
    return rows
        .map(_toDomain)
        .where((p) {
          if (p.displayName.toLowerCase().contains(key)) return true;
          final original = p.originalName?.toLowerCase();
          if (original != null && original.contains(key)) return true;
          return p.aliases.any((a) => a.toLowerCase().contains(key));
        })
        .toList();
  }

  // ────────────────────────────────────────────────────────────
  //  写入
  // ────────────────────────────────────────────────────────────

  @override
  Future<int> create(Person person) async {
    final now = _clock();

    // 在事务中同时创建人物与默认提醒规则，
    // 避免出现「人物建好了但提醒没建」的中间状态。
    return _db.transaction(() async {
      final id = await _db.into(_db.persons).insert(
            PersonsCompanion.insert(
              kind: EnumCodec.personKindToDb(person.kind),
              displayName: person.displayName,
              originalName: Value(person.originalName),
              aliases: Value(AliasCodec.toDb(person.aliases)),
              avatarPath: Value(person.avatarPath),
              avatarUrl: Value(person.avatarUrl),
              source: Value(EnumCodec.personSourceToDb(person.source)),
              sourceId: Value(person.sourceId),
              birthMonth: person.birthMonth,
              birthDay: person.birthDay,
              birthYear: Value(person.birthYear),
              isFavorite: Value(person.isFavorite),
              note: Value(person.note),
              createdAt: DateCodec.toEpochMs(now),
              updatedAt: DateCodec.toEpochMs(now),
            ),
          );

      // 默认提醒：提前 3 天 + 当天，09:00
      // 与 ReminderConfig 保持一致
      const defaultOffsets = [3, 0];
      const defaultMinuteOfDay = 9 * 60;
      for (final offset in defaultOffsets) {
        await _db.into(_db.reminderRules).insert(
              ReminderRulesCompanion.insert(
                personId: id,
                offsetDays: offset,
                minuteOfDay: defaultMinuteOfDay,
                createdAt: DateCodec.toEpochMs(now),
              ),
            );
      }

      return id;
    });
  }

  @override
  Future<void> update(Person person) async {
    await (_db.update(_db.persons)
          ..where((t) => t.id.equals(person.id)))
        .write(
      PersonsCompanion(
        kind: Value(EnumCodec.personKindToDb(person.kind)),
        displayName: Value(person.displayName),
        originalName: Value(person.originalName),
        aliases: Value(AliasCodec.toDb(person.aliases)),
        avatarPath: Value(person.avatarPath),
        avatarUrl: Value(person.avatarUrl),
        source: Value(EnumCodec.personSourceToDb(person.source)),
        sourceId: Value(person.sourceId),
        birthMonth: Value(person.birthMonth),
        birthDay: Value(person.birthDay),
        birthYear: Value(person.birthYear),
        isFavorite: Value(person.isFavorite),
        note: Value(person.note),
        updatedAt: Value(DateCodec.toEpochMs(_clock())),
      ),
    );
  }

  @override
  Future<void> delete(int id) async {
    // 外键 ON DELETE CASCADE 会一并删除提醒规则，
    // 但需确保 PRAGMA foreign_keys = ON（已在 AppDatabase.beforeOpen 中开启）。
    await (_db.delete(_db.persons)..where((t) => t.id.equals(id))).go();
  }

  @override
  Future<void> toggleFavorite(int id) async {
    final person = await findById(id);
    if (person == null) return;
    await update(person.copyWith(isFavorite: !person.isFavorite));
  }

  // ────────────────────────────────────────────────────────────
  //  提醒规则
  // ────────────────────────────────────────────────────────────

  @override
  @override
  Stream<List<ReminderRule>> watchRules(int personId) {
    // drift 的 .watch() 会在表变化时自动重新查询并推送。
    // 这是「改完立刻生效」的关键。
    final query = _db.select(_db.reminderRules)
      ..where((t) => t.personId.equals(personId));

    return query.watch().map((rows) {
      final rules = rows.map(_toRuleDomain).toList()
        ..sort((a, b) {
          final byOffset = b.offsetDays.compareTo(a.offsetDays);
          if (byOffset != 0) return byOffset;
          return a.minuteOfDay.compareTo(b.minuteOfDay);
        });
      return rules;
    });
  }

  @override
  Future<List<ReminderRule>> rulesOf(int personId) async {
    final rows = await (_db.select(_db.reminderRules)
          ..where((t) => t.personId.equals(personId)))
        .get();

    final rules = rows.map(_toRuleDomain).toList()
      ..sort((a, b) {
        // 提前天数多的排前面（提前 3 天 在 当天 之前）
        final byOffset = b.offsetDays.compareTo(a.offsetDays);
        if (byOffset != 0) return byOffset;
        return a.minuteOfDay.compareTo(b.minuteOfDay);
      });

    return rules;
  }

  @override
  Future<int> addRule(ReminderRule rule) async {
    return _db.into(_db.reminderRules).insert(
          ReminderRulesCompanion.insert(
            personId: rule.personId,
            offsetDays: rule.offsetDays,
            minuteOfDay: rule.minuteOfDay,
            enabled: Value(rule.enabled),
            createdAt: DateCodec.toEpochMs(_clock()),
          ),
        );
  }

  @override
  Future<void> updateRule(ReminderRule rule) async {
    await (_db.update(_db.reminderRules)
          ..where((t) => t.id.equals(rule.id)))
        .write(
      ReminderRulesCompanion(
        offsetDays: Value(rule.offsetDays),
        minuteOfDay: Value(rule.minuteOfDay),
        enabled: Value(rule.enabled),
      ),
    );
  }

  @override
  Future<void> deleteRule(int id) async {
    await (_db.delete(_db.reminderRules)..where((t) => t.id.equals(id))).go();
  }

  // ────────────────────────────────────────────────────────────
  //  内部
  // ────────────────────────────────────────────────────────────

  /// 按「距下次生日」升序，收藏置顶。
  List<Person> _sorted(List<PersonRow> rows) {
    final now = _clock();
    final list = rows.map(_toDomain).toList();

    list.sort((a, b) {
      if (a.isFavorite != b.isFavorite) return a.isFavorite ? -1 : 1;
      final da = BirthdayCalculator.daysUntil(
        month: a.birthMonth,
        day: a.birthDay,
        now: now,
      );
      final db = BirthdayCalculator.daysUntil(
        month: b.birthMonth,
        day: b.birthDay,
        now: now,
      );
      if (da != db) return da.compareTo(db);
      return a.displayName.compareTo(b.displayName);
    });

    return list;
  }

  Person _toDomain(PersonRow row) {
    return Person(
      id: row.id,
      kind: EnumCodec.personKindFromDb(row.kind),
      displayName: row.displayName,
      originalName: row.originalName,
      aliases: AliasCodec.fromDb(row.aliases),
      avatarPath: row.avatarPath,
      avatarUrl: row.avatarUrl,
      source: EnumCodec.personSourceFromDb(row.source),
      sourceId: row.sourceId,
      birthMonth: row.birthMonth,
      birthDay: row.birthDay,
      birthYear: row.birthYear,
      isFavorite: row.isFavorite,
      note: row.note,
      createdAt: DateCodec.fromEpochMs(row.createdAt),
      updatedAt: DateCodec.fromEpochMs(row.updatedAt),
    );
  }

  ReminderRule _toRuleDomain(ReminderRuleRow row) {
    return ReminderRule(
      id: row.id,
      personId: row.personId,
      offsetDays: row.offsetDays,
      minuteOfDay: row.minuteOfDay,
      enabled: row.enabled,
    );
  }
}
