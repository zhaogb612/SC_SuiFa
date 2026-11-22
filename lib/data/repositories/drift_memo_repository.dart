/// 备忘录仓储的 drift 实现。
library;

import 'package:drift/drift.dart';

import '../../domain/models/memo.dart';
// 数据库里由 Memos 表生成的 data class 也叫 Memo，
// 与领域模型同名。用别名区分，避免歧义。
import '../database/app_database.dart' as db;
import 'memo_repository.dart';

/// 基于 drift 的实现。
class DriftMemoRepository implements MemoRepository {
  /// 创建仓储。
  DriftMemoRepository(this._db);

  final db.AppDatabase _db;

  @override
  Stream<List<Memo>> watchAll() {
    final query = _db.select(_db.memos);

    return query.watch().map((rows) {
      final list = rows.map(_toDomain).toList();
      list.sort(_compare);
      return list;
    });
  }

  @override
  Future<Memo?> findById(int id) async {
    final row = await (_db.select(_db.memos)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    return row == null ? null : _toDomain(row);
  }

  @override
  Future<int> create(Memo memo) async {
    final now = _epoch(memo.createdAt);
    return _db.into(_db.memos).insert(
          db.MemosCompanion.insert(
            title: Value(memo.title),
            content: Value(memo.content),
            isDone: Value(memo.isDone),
            isPinned: Value(memo.isPinned),
            remindAt: Value(
              memo.remindAt == null ? null : _epoch(memo.remindAt!),
            ),
            createdAt: now,
            updatedAt: now,
          ),
        );
  }

  @override
  Future<void> update(Memo memo) async {
    await (_db.update(_db.memos)..where((t) => t.id.equals(memo.id))).write(
      db.MemosCompanion(
        title: Value(memo.title),
        content: Value(memo.content),
        isDone: Value(memo.isDone),
        isPinned: Value(memo.isPinned),
        remindAt: Value(
          memo.remindAt == null ? null : _epoch(memo.remindAt!),
        ),
        updatedAt: Value(_epoch(DateTime.now())),
      ),
    );
  }

  @override
  Future<void> delete(int id) async {
    await (_db.delete(_db.memos)..where((t) => t.id.equals(id))).go();
  }

  @override
  Future<void> toggleDone(int id) async {
    final memo = await findById(id);
    if (memo == null) return;
    await update(memo.copyWith(isDone: !memo.isDone));
  }

  @override
  Future<void> togglePinned(int id) async {
    final memo = await findById(id);
    if (memo == null) return;
    await update(memo.copyWith(isPinned: !memo.isPinned));
  }

  // ── 映射 ────────────────────────────────────────────────────

  Memo _toDomain(db.Memo row) {
    return Memo(
      id: row.id,
      title: row.title,
      content: row.content,
      isDone: row.isDone,
      isPinned: row.isPinned,
      remindAt: row.remindAt == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(row.remindAt!),
      createdAt: DateTime.fromMillisecondsSinceEpoch(row.createdAt),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(row.updatedAt),
    );
  }

  static int _epoch(DateTime t) => t.millisecondsSinceEpoch;

  /// 排序：置顶 → 未完成 → 更新时间倒序。
  static int _compare(Memo a, Memo b) {
    if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
    if (a.isDone != b.isDone) return a.isDone ? 1 : -1;
    return b.updatedAt.compareTo(a.updatedAt);
  }
}
