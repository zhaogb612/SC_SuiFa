/// 日记仓储的内存实现。
///
/// 与 [InMemoryPersonRepository] 同理：让 UI 在 drift 代码生成完成前
/// 就能跑通，同时作为接口的契约测试基准。
///
/// 加密日记的实现用**内存中的「假加密」**——
/// 它不真正加密，只模拟「需要解锁才能访问」的行为。
/// 真实加密由 `EncryptedDatabaseManager` 在设备上完成。
library;

import 'dart:async';

import '../../domain/models/diary_entry.dart';
import 'diary_repository.dart';

/// 内存版普通日记仓储。
class InMemoryDiaryRepository implements DiaryRepository {
  /// 创建仓储。
  InMemoryDiaryRepository({
    List<DiaryEntry> initialEntries = const [],
    DateTime Function()? clock,
  })  : _clock = clock ?? DateTime.now,
        _nextId = 1 {
    for (final e in initialEntries) {
      _entries[e.id] = e;
      if (e.id >= _nextId) _nextId = e.id + 1;
    }
  }

  final DateTime Function() _clock;

  final Map<int, DiaryEntry> _entries = {};

  int _nextId;

  final _changes = StreamController<void>.broadcast();

  /// 释放资源。
  void dispose() {
    _changes.close();
  }

  void _notify() {
    if (!_changes.isClosed) _changes.add(null);
  }

  /// 全部日记，按日期倒序（同日按更新时间倒序）。
  List<DiaryEntry> _sorted() {
    final list = _entries.values.toList();
    list.sort((a, b) {
      final byDate = b.entryDate.compareTo(a.entryDate);
      if (byDate != 0) return byDate;
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return list;
  }

  @override
  Stream<List<DiaryEntry>> watchAll() async* {
    yield _sorted();
    yield* _changes.stream.map((_) => _sorted());
  }

  @override
  Future<List<DiaryEntry>> findByDate(DateTime date) async {
    final target = _dateOnly(date);
    return _sorted()
        .where((e) => _dateOnly(e.entryDate) == target)
        .toList();
  }

  @override
  Future<int> create(DiaryEntry entry) async {
    final now = _clock();
    final id = _nextId++;
    _entries[id] = entry.copyWith(
      id: id,
      createdAt: now,
      updatedAt: now,
    );
    _notify();
    return id;
  }

  @override
  Future<void> update(DiaryEntry entry) async {
    if (!_entries.containsKey(entry.id)) {
      throw StateError('日记不存在: ${entry.id}');
    }
    _entries[entry.id] = entry.copyWith(updatedAt: _clock());
    _notify();
  }

  @override
  Future<void> delete(int id) async {
    _entries.remove(id);
    _notify();
  }

  @override
  Future<List<DiaryEntry>> search(String keyword) async {
    final key = keyword.trim().toLowerCase();
    if (key.isEmpty) return const [];

    return _sorted().where((e) {
      if (e.content.toLowerCase().contains(key)) return true;
      final title = e.title?.toLowerCase();
      return title != null && title.contains(key);
    }).toList();
  }

  static DateTime _dateOnly(DateTime dt) =>
      DateTime(dt.year, dt.month, dt.day);
}

/// 内存版加密日记仓储。
///
/// **不做真实加密**，只模拟「需解锁才能访问」的生命周期。
/// 真实加密见 `EncryptedDatabaseManager`。
class InMemoryEncryptedDiaryRepository implements EncryptedDiaryRepository {
  /// 创建仓储。
  InMemoryEncryptedDiaryRepository({DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  final Map<int, DiaryEntry> _entries = {};
  final _changes = StreamController<void>.broadcast();

  int _nextId = 1;
  String? _password;
  bool _unlocked = false;

  /// 解锁失败次数（用于测试锁定逻辑）。
  int failedAttempts = 0;

  /// 释放资源。
  void dispose() {
    _changes.close();
  }

  void _notify() {
    if (!_changes.isClosed) _changes.add(null);
  }

  void _requireUnlocked() {
    if (!_unlocked) throw const DiaryLockedException();
  }

  @override
  bool get hasPassword => _password != null;

  @override
  bool get isUnlocked => _unlocked;

  @override
  Future<void> setupPassword(String password) async {
    if (_password != null) {
      throw StateError('密码已设置，请使用 changePassword');
    }
    _password = password;
    _unlocked = true;
  }

  @override
  Future<void> unlock(String password) async {
    if (_password == null) {
      throw StateError('尚未设置密码');
    }
    if (password != _password) {
      failedAttempts++;
      throw const WrongPasswordException();
    }
    failedAttempts = 0;
    _unlocked = true;
  }

  @override
  Future<void> lock() async {
    _unlocked = false;
  }

  @override
  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    if (oldPassword != _password) {
      throw const WrongPasswordException();
    }
    _password = newPassword;
  }

  List<DiaryEntry> _sorted() {
    final list = _entries.values.toList();
    list.sort((a, b) {
      final byDate = b.entryDate.compareTo(a.entryDate);
      if (byDate != 0) return byDate;
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return list;
  }

  @override
  Stream<List<DiaryEntry>> watchAll() async* {
    _requireUnlocked();
    yield _sorted();
    yield* _changes.stream.map((_) => _sorted());
  }

  @override
  Future<List<DiaryEntry>> findByDate(DateTime date) async {
    _requireUnlocked();
    final target = DateTime(date.year, date.month, date.day);
    return _sorted()
        .where((e) =>
            DateTime(e.entryDate.year, e.entryDate.month, e.entryDate.day) ==
            target)
        .toList();
  }

  @override
  Future<int> create(DiaryEntry entry) async {
    _requireUnlocked();
    final now = _clock();
    final id = _nextId++;
    _entries[id] = entry.copyWith(
      id: id,
      encrypted: true,
      createdAt: now,
      updatedAt: now,
    );
    _notify();
    return id;
  }

  @override
  Future<void> update(DiaryEntry entry) async {
    _requireUnlocked();
    if (!_entries.containsKey(entry.id)) {
      throw StateError('日记不存在: ${entry.id}');
    }
    _entries[entry.id] = entry.copyWith(updatedAt: _clock());
    _notify();
  }

  @override
  Future<void> delete(int id) async {
    _requireUnlocked();
    _entries.remove(id);
    _notify();
  }

  @override
  Future<List<DiaryEntry>> search(String keyword) async {
    _requireUnlocked();
    final key = keyword.trim().toLowerCase();
    if (key.isEmpty) return const [];
    return _sorted().where((e) {
      if (e.content.toLowerCase().contains(key)) return true;
      final title = e.title?.toLowerCase();
      return title != null && title.contains(key);
    }).toList();
  }
}
