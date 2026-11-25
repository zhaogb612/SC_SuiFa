/// 基于 drift 的日记仓储实现。
///
/// 包含两个实现：
/// - [DriftDiaryRepository]：普通日记，存于 `app_data.db`
/// - [DriftEncryptedDiaryRepository]：加密日记，存于独立的加密库
///
/// 两者的分离原因见 `docs/06-加密日记设计.md` §6：
/// 加密库打开需要密码，不能随应用启动打开，
/// 否则用户每次开应用都要输密码。
library;

import 'package:drift/drift.dart';

import '../../domain/models/diary_entry.dart';
import '../database/app_database.dart';
import '../database/encrypted_database.dart';
import '../database/mappers.dart';
import 'diary_repository.dart';

/// drift 实现的普通日记仓储。
class DriftDiaryRepository implements DiaryRepository {
  /// 创建仓储。
  DriftDiaryRepository(this._db, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final AppDatabase _db;
  final DateTime Function() _clock;

  @override
  Stream<List<DiaryEntry>> watchAll() {
    // entry_date 存为 YYYY-MM-DD，字典序即时间序，可直接倒序排列
    final query = _db.select(_db.diaryEntries)
      ..orderBy([
        (t) => OrderingTerm(
              expression: t.entryDate,
              mode: OrderingMode.desc,
            ),
        (t) => OrderingTerm(
              expression: t.updatedAt,
              mode: OrderingMode.desc,
            ),
      ]);

    return query.watch().map(
          (rows) => rows.map(_toDomain).toList(),
        );
  }

  @override
  Future<List<DiaryEntry>> findByDate(DateTime date) async {
    final key = DateCodec.toDateString(date);
    final rows = await (_db.select(_db.diaryEntries)
          ..where((t) => t.entryDate.equals(key))
          ..orderBy([
            (t) => OrderingTerm(
                  expression: t.updatedAt,
                  mode: OrderingMode.desc,
                ),
          ]))
        .get();

    return rows.map(_toDomain).toList();
  }

  @override
  Future<int> create(DiaryEntry entry) async {
    final now = _clock();
    return _db.into(_db.diaryEntries).insert(
          DiaryEntriesCompanion.insert(
            entryDate: DateCodec.toDateString(entry.entryDate),
            title: Value(entry.title),
            content: entry.content,
            contentDelta: Value(entry.contentDelta),
            mood: Value(EnumCodec.diaryMoodToDb(entry.mood)),
            createdAt: DateCodec.toEpochMs(now),
            updatedAt: DateCodec.toEpochMs(now),
          ),
        );
  }

  @override
  Future<void> update(DiaryEntry entry) async {
    await (_db.update(_db.diaryEntries)
          ..where((t) => t.id.equals(entry.id)))
        .write(
      DiaryEntriesCompanion(
        entryDate: Value(DateCodec.toDateString(entry.entryDate)),
        title: Value(entry.title),
        content: Value(entry.content),
        // ⚠️ 必须写 contentDelta，否则富文本样式与附件 embed 全部丢失。
        // 曾经漏掉这一行，导致「编辑保存后重开变成乱码」：
        // 纯文本里 embed 只是 U+FFFC 占位符。
        contentDelta: Value(entry.contentDelta),
        mood: Value(EnumCodec.diaryMoodToDb(entry.mood)),
        updatedAt: Value(DateCodec.toEpochMs(_clock())),
      ),
    );
  }

  @override
  Future<void> delete(int id) async {
    await (_db.delete(_db.diaryEntries)..where((t) => t.id.equals(id))).go();
  }

  @override
  Future<List<DiaryEntry>> search(String keyword) async {
    final key = keyword.trim();
    if (key.isEmpty) return const [];

    // 用 LIKE 做简单包含匹配。
    // 正文可能很大，但日记总量在数千条级别，全表扫描可接受。
    final pattern = '%$key%';
    final rows = await (_db.select(_db.diaryEntries)
          ..where((t) => t.content.like(pattern) | t.title.like(pattern))
          ..orderBy([
            (t) => OrderingTerm(
                  expression: t.entryDate,
                  mode: OrderingMode.desc,
                ),
          ]))
        .get();

    return rows.map(_toDomain).toList();
  }

  DiaryEntry _toDomain(DiaryEntryRow row) {
    return DiaryEntry(
      id: row.id,
      entryDate: DateCodec.fromDateString(row.entryDate),
      title: row.title,
      content: row.content,
      // ⚠️ 必须映射 contentDelta。
      //
      // 这里曾经漏掉，是「保存后重开变乱码」的**直接原因**：
      // 列里有值，但映射时丢弃 → 读回来永远是 null →
      // 编辑器回退到纯文本 → 纯文本里附件只是 U+FFFC 占位符 →
      // 用户看到的就是乱码。
      //
      // 注意：写入端（create/update）也有过漏写，
      // 两端都必须正确，链路才能通。
      contentDelta: row.contentDelta,
      mood: EnumCodec.diaryMoodFromDb(row.mood),
      encrypted: false,
      createdAt: DateCodec.fromEpochMs(row.createdAt),
      updatedAt: DateCodec.fromEpochMs(row.updatedAt),
    );
  }
}

/// 基于加密数据库的日记仓储。
///
/// 使用 [EncryptedDatabaseManager] 管理加密库的打开与关闭，
/// 密钥由调用方从 secure storage 取出后传入。
///
/// **安全约定**：
/// - 主密钥只以 `Uint8List` 形式在内存中短暂存在
/// - [lock] 时立即释放数据库句柄
/// - 绝不把密钥写入日志
class DriftEncryptedDiaryRepository implements EncryptedDiaryRepository {
  /// 创建仓储。
  ///
  /// [manager] 负责数据库的打开与关闭；
  /// [clock] 仅供测试注入。
  DriftEncryptedDiaryRepository({
    required EncryptedDatabaseManager manager,
    DateTime Function()? clock,
  })  : _manager = manager,
        _clock = clock ?? DateTime.now;

  final EncryptedDatabaseManager _manager;
  final DateTime Function() _clock;

  bool _hasPassword = false;

  @override
  bool get hasPassword => _hasPassword;

  @override
  bool get isUnlocked => _manager.isOpen;

  /// 标记「已设置过密码」。
  ///
  /// 由外部在读取 secure storage 后调用——因为仓储本身
  /// 不接触 secure storage，避免把密钥管理逻辑混进来。
  void markPasswordExists() {
    _hasPassword = true;
  }

  @override
  Future<void> setupPassword(String password) async {
    // 实际的密码设置流程在 DiaryUnlockService.setupPassword()，
    // 那里负责生成盐、派生密钥、持久化盐与校验值。
    //
    // 本方法只保留接口一致性；UI 应直接使用 DiaryUnlockService。
    throw UnimplementedError(
      '请使用 DiaryUnlockService.setupPassword()，'
      '它负责密钥派生与盐的持久化。',
    );
  }

  @override
  Future<void> unlock(String password) async {
    throw UnimplementedError(
      '请使用 DiaryUnlockService.unlock()，'
      '它负责从 secure storage 取出盐与校验值并验证密码。',
    );
  }

  @override
  Future<void> lock() async {
    _manager.close();
  }

  @override
  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    throw UnimplementedError(
      '修改密码需要重新加密整个数据库，待 P6 实现。',
    );
  }

  // ── 日记读写 ────────────────────────────────────────────────

  @override
  Stream<List<DiaryEntry>> watchAll() async* {
    _requireUnlocked();
    // 加密库不支持 drift 的响应式查询（未绑定 drift），
    // 因此手动实现：每次变更后重新查询。
    yield _queryAll();
  }

  @override
  Future<List<DiaryEntry>> findByDate(DateTime date) async {
    _requireUnlocked();
    final key = DateCodec.toDateString(date);
    return _queryAll().where((e) =>
        DateCodec.toDateString(e.entryDate) == key).toList();
  }

  @override
  Future<int> create(DiaryEntry entry) async {
    _requireUnlocked();
    final now = _clock();
    final db = _manager.database;

    db.execute(
      'INSERT INTO encrypted_entries '
      '(entry_date, title, content, content_delta, mood, created_at, updated_at) '
      'VALUES (?, ?, ?, ?, ?, ?, ?)',
      [
        DateCodec.toDateString(entry.entryDate),
        entry.title,
        entry.content,
        // 必须存 Delta：纯文本无法表达附件 embed，
        // 只会留下一串 U+FFFC 占位符
        entry.contentDelta,
        EnumCodec.diaryMoodToDb(entry.mood),
        DateCodec.toEpochMs(now),
        DateCodec.toEpochMs(now),
      ],
    );

    return db.lastInsertRowId;
  }

  @override
  Future<void> update(DiaryEntry entry) async {
    _requireUnlocked();
    _manager.database.execute(
      'UPDATE encrypted_entries SET entry_date = ?, title = ?, '
      'content = ?, content_delta = ?, mood = ?, updated_at = ? '
      'WHERE id = ?',
      [
        DateCodec.toDateString(entry.entryDate),
        entry.title,
        entry.content,
        entry.contentDelta,
        EnumCodec.diaryMoodToDb(entry.mood),
        DateCodec.toEpochMs(_clock()),
        entry.id,
      ],
    );
  }

  @override
  Future<void> delete(int id) async {
    _requireUnlocked();
    _manager.database
        .execute('DELETE FROM encrypted_entries WHERE id = ?', [id]);
  }

  @override
  Future<List<DiaryEntry>> search(String keyword) async {
    _requireUnlocked();
    final key = keyword.trim();
    if (key.isEmpty) return const [];

    return _queryAll().where((e) =>
        e.content.contains(key) ||
        (e.title?.contains(key) ?? false)).toList();
  }

  List<DiaryEntry> _queryAll() {
    final rows = _manager.database.select(
      'SELECT id, entry_date, title, content, content_delta, mood, '
      'created_at, updated_at '
      'FROM encrypted_entries ORDER BY entry_date DESC, updated_at DESC',
    );

    return rows.map((row) {
      return DiaryEntry(
        id: row['id'] as int,
        entryDate: DateCodec.fromDateString(row['entry_date'] as String),
        title: row['title'] as String?,
        content: row['content'] as String,
        contentDelta: row['content_delta'] as String?,
        mood: EnumCodec.diaryMoodFromDb(row['mood'] as String?),
        encrypted: true,
        createdAt: DateCodec.fromEpochMs(row['created_at'] as int),
        updatedAt: DateCodec.fromEpochMs(row['updated_at'] as int),
      );
    }).toList();
  }

  void _requireUnlocked() {
    if (!_manager.isOpen) throw const DiaryLockedException();
  }
}
