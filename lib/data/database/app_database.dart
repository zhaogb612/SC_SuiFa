/// drift 数据库定义。
///
/// **当前为骨架**：表已定义，但 DAO 与迁移逻辑待 P2 阶段实现。
///
/// ⚠️ 本文件需要 `dart run build_runner build` 生成 `app_database.g.dart`。
/// 生成产物不包含在当前仓库中（原因见 README「项目状态」）。
///
/// 表结构说明见 `docs/09-数据模型.md`。
library;

import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'tables.dart';

part 'app_database.g.dart';

/// 当前 schema 版本。
///
/// 每次修改表结构必须递增，并在 [AppDatabase.migration] 中添加迁移步骤。
///
/// 版本历史：
/// · 1 — 初始结构
/// · 2 — 新增 `persons.birth_year` 列
///       （模型一直有 birthYear，但表里没有列，值被静默丢弃）
const int kSchemaVersion = 4;

/// 数据库文件名。
const String kDatabaseFileName = 'app_data.db';

/// 应用主数据库。
///
/// 存储人物、提醒规则、普通日记、缓存与设置。
/// 加密日记使用**独立的加密数据库**，不在此处。
@DriftDatabase(
  tables: [
    Persons,
    ReminderRules,
    DiaryEntries,
    ScheduledNotifications,
    CharacterCaches,
    AppSettings,
    Memos,
  ],
)
class AppDatabase extends _$AppDatabase {
  /// 使用默认的本地文件打开数据库。
  AppDatabase() : super(_openConnection());

  /// 供测试注入自定义执行器（内存数据库等）。
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => kSchemaVersion;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          // TODO(P2): 创建 FTS5 全文索引虚拟表
          //   CREATE VIRTUAL TABLE character_fts USING fts5(...)
        },
        onUpgrade: (m, from, to) async {
          // 按版本号逐步迁移。
          // 规则：只增不删；新增 NOT NULL 列必须有默认值；
          //      每一步都要有测试覆盖。

          // ── v1 → v2：新增 birth_year 列 ──────────────────────
          //
          // 背景：`Person` 模型一直有 birthYear 字段，
          // 编辑页也有年份选择器，但 Persons 表**没有这一列**。
          // 用户选的年份在写入时被静默丢弃，重启后消失。
          //
          // 这一列可空：动漫角色的出生年份多为虚构，
          // 只有身边人才会填。
          if (from < 2) {
            await m.addColumn(persons, persons.birthYear);
          }

          // ── v2 → v3：日记支持富文本 ──────────────────────
          // content_delta 存 Quill Delta（JSON），可空。
          if (from < 3) {
            await m.addColumn(diaryEntries, diaryEntries.contentDelta);
          }

          // ── v3 → v4：新增备忘录表 ──────────────────────────
          if (from < 4) {
            await m.createTable(memos);
          }
        },
        beforeOpen: (details) async {
          // 外键约束默认关闭，必须显式开启，
          // 否则 ON DELETE CASCADE 不会生效。
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}

/// 打开本地数据库连接。
///
/// 使用后台 isolate 执行 SQL，避免阻塞 UI 线程。
LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, kDatabaseFileName));
    return NativeDatabase.createInBackground(file);
  });
}
