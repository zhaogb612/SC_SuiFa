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
const int kSchemaVersion = 1;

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
          // TODO(P2): 按版本号逐步迁移。
          //   规则：只增不删；新增 NOT NULL 列必须有默认值；
          //        每一步都要有测试覆盖。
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
