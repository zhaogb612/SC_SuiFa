/// 人物仓储的内存实现。
///
/// **为什么先做内存实现**：
/// 1. 它让整个应用在 drift 代码生成完成前就能跑起来
/// 2. 它是单元测试的理想替身（无需数据库）
/// 3. 它验证了 [PersonRepository] 接口设计是否合理
///
/// 待 P2 后期 drift 生成代码就绪后，再补一个
/// `DriftPersonRepository`，两者实现同一接口，
/// UI 层无需任何改动。
///
/// 本文件**不依赖 Flutter**，可在纯 Dart 测试中使用。
library;

import 'dart:async';

import '../../core/utils/birthday_calculator.dart';
import '../../domain/models/person.dart';
import '../../domain/models/reminder_rule.dart';
import '../services/character_dataset.dart';
import 'person_repository.dart';

/// 基于内存的 [PersonRepository] 实现。
///
/// 数据在进程内保存，关闭应用后丢失。
/// 仅供开发调试与测试使用。
class InMemoryPersonRepository implements PersonRepository {
  /// 创建仓储。
  ///
  /// [initialPersons] 与 [initialRules] 用于测试时注入初始数据。
  InMemoryPersonRepository({
    List<Person> initialPersons = const [],
    List<ReminderRule> initialRules = const [],
    DateTime Function()? clock,
  })  : _clock = clock ?? DateTime.now,
        _nextPersonId = 1,
        _nextRuleId = 1 {
    for (final p in initialPersons) {
      _persons[p.id] = p;
      if (p.id >= _nextPersonId) _nextPersonId = p.id + 1;
    }
    for (final r in initialRules) {
      _rules[r.personId] ??= [];
      _rules[r.personId]!.add(r);
      if (r.id >= _nextRuleId) _nextRuleId = r.id + 1;
    }
  }

  final DateTime Function() _clock;

  final Map<int, Person> _persons = {};
  final Map<int, List<ReminderRule>> _rules = {};

  int _nextPersonId;
  int _nextRuleId;

  /// 每个 Stream 的广播控制器。
  /// 使用 broadcast 是因为可能有多个 Widget 同时监听。
  final _changes = StreamController<void>.broadcast();

  /// 释放资源。
  void dispose() {
    _changes.close();
  }

  /// 通知所有监听者数据已变更。
  void _notify() {
    if (!_changes.isClosed) _changes.add(null);
  }

  // ────────────────────────────────────────────────────────────
  //  查询
  // ────────────────────────────────────────────────────────────

  @override
  Stream<List<Person>> watchAll() async* {
    yield _sortedAll();
    yield* _changes.stream.map((_) => _sortedAll());
  }

  @override
  Stream<List<Person>> watchToday() async* {
    List<Person> filter() => _sortedAll()
        .where((p) => BirthdayCalculator.isToday(
              month: p.birthMonth,
              day: p.birthDay,
              now: _clock(),
            ))
        .toList();

    yield filter();
    yield* _changes.stream.map((_) => filter());
  }

  @override
  Future<Person?> findById(int id) async => _persons[id];

  @override
  Future<List<Person>> search(String keyword) async {
    final key = keyword.trim().toLowerCase();
    if (key.isEmpty) return const [];

    return _persons.values.where((p) {
      if (p.displayName.toLowerCase().contains(key)) return true;
      final original = p.originalName?.toLowerCase();
      if (original != null && original.contains(key)) return true;
      return p.aliases.any((a) => a.toLowerCase().contains(key));
    }).toList();
  }

  // ────────────────────────────────────────────────────────────
  //  写入
  // ────────────────────────────────────────────────────────────

  @override
  Future<int> create(Person person) async {
    final now = _clock();
    final id = _nextPersonId++;
    final stored = person.copyWith(
      id: id,
      createdAt: now,
      updatedAt: now,
    );
    _persons[id] = stored;

    // 按约定自动创建默认提醒规则。
    // 规则来自 ReminderConfig，此处直接内联以避免引入 Flutter 依赖，
    // 由调用方保证传入的 person 已包含期望的提醒设置时也可覆盖。
    _ensureDefaultRules(id, now);

    _notify();
    return id;
  }

  @override
  Future<void> update(Person person) async {
    if (!_persons.containsKey(person.id)) {
      throw StateError('人物不存在: ${person.id}');
    }
    _persons[person.id] = person.copyWith(updatedAt: _clock());
    _notify();
  }

  @override
  Future<void> delete(int id) async {
    _persons.remove(id);
    _rules.remove(id); // 模拟 ON DELETE CASCADE
    _notify();
  }

  @override
  Future<void> toggleFavorite(int id) async {
    final p = _persons[id];
    if (p == null) return;
    _persons[id] = p.copyWith(
      isFavorite: !p.isFavorite,
      updatedAt: _clock(),
    );
    _notify();
  }

  // ────────────────────────────────────────────────────────────
  //  提醒规则
  // ────────────────────────────────────────────────────────────

  @override
  @override
  Stream<List<ReminderRule>> watchRules(int personId) {
    // 内存实现用轮询模拟流。真实实现走 drift 的 .watch()，
    // 数据库一变立刻推送；这里只是让测试能验证
    // 「UI 会随规则变化刷新」。
    return Stream.periodic(
      const Duration(milliseconds: 50),
      (_) => personId,
    ).map((_) {
      final list = _rules[personId] ?? const <ReminderRule>[];
      return [...list]..sort((a, b) {
          final byOffset = b.offsetDays.compareTo(a.offsetDays);
          if (byOffset != 0) return byOffset;
          return a.minuteOfDay.compareTo(b.minuteOfDay);
        });
    });
  }

  @override
  Future<List<ReminderRule>> rulesOf(int personId) async {
    final list = _rules[personId] ?? const <ReminderRule>[];
    return [...list]..sort((a, b) {
        // 提前天数多的排前面（提前 3 天 在 当天 之前）
        final byOffset = b.offsetDays.compareTo(a.offsetDays);
        if (byOffset != 0) return byOffset;
        return a.minuteOfDay.compareTo(b.minuteOfDay);
      });
  }

  @override
  Future<int> addRule(ReminderRule rule) async {
    final id = _nextRuleId++;
    _rules[rule.personId] ??= [];
    _rules[rule.personId]!.add(rule.copyWith(id: id));
    _notify();
    return id;
  }

  @override
  Future<void> updateRule(ReminderRule rule) async {
    final list = _rules[rule.personId];
    if (list == null) return;
    final idx = list.indexWhere((r) => r.id == rule.id);
    if (idx >= 0) {
      list[idx] = rule;
      _notify();
    }
  }

  @override
  Future<void> deleteRule(int id) async {
    for (final list in _rules.values) {
      final before = list.length;
      list.removeWhere((r) => r.id == id);
      if (list.length != before) {
        _notify();
        return;
      }
    }
  }

  // ────────────────────────────────────────────────────────────
  //  内部
  // ────────────────────────────────────────────────────────────

  /// 按「距下次生日天数」升序排序，收藏的置顶。
  List<Person> _sortedAll() {
    final now = _clock();
    final list = _persons.values.toList();

    list.sort((a, b) {
      // 收藏优先
      if (a.isFavorite != b.isFavorite) {
        return a.isFavorite ? -1 : 1;
      }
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

  /// 为新建的人物创建默认提醒规则。
  ///
  /// 与 `ReminderConfig.defaultOffsetDays` 保持一致
  /// （提前 3 天 + 当天，09:00）。
  /// 这里内联常量是为了让本文件不依赖 Flutter。
  void _ensureDefaultRules(int personId, DateTime now) {
    const defaultOffsets = [3, 0];
    const defaultMinuteOfDay = 9 * 60;

    for (final offset in defaultOffsets) {
      _rules[personId] ??= [];
      _rules[personId]!.add(
        ReminderRule(
          id: _nextRuleId++,
          personId: personId,
          offsetDays: offset,
          minuteOfDay: defaultMinuteOfDay,
        ),
      );
    }
  }

  /// 从数据集记录导入一个人物。
  ///
  /// 便捷方法，供 UI「从搜索结果添加」使用。
  Future<int> createFromDataset(CharacterRecord record) {
    final now = _clock();
    return create(
      Person(
        id: 0, // 会被 create 覆盖
        kind: PersonKind.anime,
        displayName: record.name,
        originalName: record.nameOriginal,
        aliases: record.aliases,
        avatarUrl: record.avatar,
        source: switch (record.source) {
          'bgm' => PersonSource.bgm,
          'anilist' => PersonSource.anilist,
          'jikan' => PersonSource.jikan,
          _ => PersonSource.manual,
        },
        sourceId: record.sourceId,
        birthMonth: record.month,
        birthDay: record.day,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }
}
