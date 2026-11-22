/// drift 表定义。
///
/// 这里是数据库结构的**唯一权威定义**。
/// 表结构的设计说明见 `docs/09-数据模型.md`。
///
/// 注意：本文件引入 drift 注解，需运行 `dart run build_runner build`
/// 生成 `app_database.g.dart`。当前仓库未包含生成产物（见 README 的
/// 「项目状态」说明）。
library;

import 'package:drift/drift.dart';

/// 人物表。
///
/// 动漫角色与现实联系人共用此表，通过 [PersonKind] 区分。
@DataClassName('PersonRow')
class Persons extends Table {
  /// 主键。
  IntColumn get id => integer().autoIncrement()();

  /// 类型：`'anime'` 或 `'real'`。
  TextColumn get kind => text()();

  /// 显示名（中文优先）。
  TextColumn get displayName => text()();

  /// 原名（日文/罗马音）。
  TextColumn get originalName => text().nullable()();

  /// 别名列表，JSON 数组字符串。
  TextColumn get aliases => text().nullable()();

  /// 本地头像路径。
  TextColumn get avatarPath => text().nullable()();

  /// 远程头像地址。
  TextColumn get avatarUrl => text().nullable()();

  /// 数据来源：`'bgm'` / `'anilist'` / `'jikan'` / `'manual'`。
  TextColumn get source => text().nullable()();

  /// 上游 ID。
  TextColumn get sourceId => text().nullable()();

  /// 出生月份 1–12。
  IntColumn get birthMonth => integer()();

  /// 出生年份（可选）。
  ///
  /// ═══════════════════════════════════════════════════════════
  ///  ⚠️ 这一列曾经不存在
  /// ═══════════════════════════════════════════════════════════
  ///
  /// `Person` 模型一直有 `birthYear` 字段，编辑页也有年份选择器，
  /// 但**数据表里没有对应的列**。
  ///
  /// 结果：用户选了年份，存进 `Person` 对象，调用仓储写入时
  /// `row.birthYear` 列不存在，值被静默丢弃——
  /// 重启应用后年份就没了，列表当然显示不出来。
  ///
  /// 这类 bug 特别隐蔽：没有任何报错，UI 也「看起来」做了，
  /// 但数据根本没落盘。
  ///
  /// 动漫角色多为 null（出生年份是虚构的），
  /// 身边人才会填。
  IntColumn get birthYear => integer().nullable()();

  /// 出生日 1–31。
  IntColumn get birthDay => integer()();

  /// 是否收藏。
  BoolColumn get isFavorite =>
      boolean().withDefault(const Constant(false))();

  /// 备注。
  TextColumn get note => text().nullable()();

  /// 创建时间（epoch ms）。
  IntColumn get createdAt => integer()();

  /// 最后修改时间（epoch ms）。
  IntColumn get updatedAt => integer()();

}

/// 提醒规则表。
@DataClassName('ReminderRuleRow')
class ReminderRules extends Table {
  /// 主键。
  IntColumn get id => integer().autoIncrement()();

  /// 关联人物。级联删除。
  IntColumn get personId =>
      integer().references(Persons, #id, onDelete: KeyAction.cascade)();

  /// 提前天数，0 = 当天。
  IntColumn get offsetDays => integer()();

  /// 当天第几分钟（0–1439）。
  IntColumn get minuteOfDay => integer()();

  /// 是否启用。
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();

  /// 创建时间（epoch ms）。
  IntColumn get createdAt => integer()();
}

/// 普通日记表。
///
/// 加密日记存于独立的 `encrypted_diary.db`，不在此表。
@DataClassName('DiaryEntryRow')
class DiaryEntries extends Table {
  /// 主键。
  IntColumn get id => integer().autoIncrement()();

  /// 日期，`YYYY-MM-DD` 文本。字典序即时间序。
  TextColumn get entryDate => text()();

  /// 标题。
  TextColumn get title => text().nullable()();

  /// 正文（纯文本，用于摘要与搜索）。
  TextColumn get content => text()();

  /// 富文本 Delta（JSON 字符串）。
  ///
  /// 为 null 表示早期版本的纯文本日记。
  TextColumn get contentDelta => text().nullable()();

  /// 心情标签。
  TextColumn get mood => text().nullable()();

  /// 创建时间（epoch ms）。
  IntColumn get createdAt => integer()();

  /// 最后修改时间（epoch ms）。
  IntColumn get updatedAt => integer()();
}

/// 已排程通知映射表。
///
/// 用于精确取消通知。这是派生数据，可随时重建。
@DataClassName('ScheduledNotificationRow')
class ScheduledNotifications extends Table {
  /// 平台通知 ID。
  IntColumn get notifId => integer()();

  /// 关联人物。
  IntColumn get personId => integer()();

  /// 关联规则。
  IntColumn get ruleId => integer().nullable()();

  /// 触发时刻（epoch ms）。
  IntColumn get fireAt => integer()();

  /// 用途：`'advance'` / `'today'` / `'summary'`。
  TextColumn get purpose => text()();

  /// 创建时间（epoch ms）。
  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {notifId};
}

/// 角色缓存表。
///
/// 缓存远程 API 的查询结果，避免重复请求。
@DataClassName('CharacterCacheRow')
class CharacterCaches extends Table {
  /// 复合 ID，如 `'bgm:12345'`。
  TextColumn get id => text()();

  /// 名称。
  TextColumn get name => text()();

  /// 原名。
  TextColumn get nameOriginal => text().nullable()();

  /// 别名，JSON 数组。
  TextColumn get aliases => text().nullable()();

  /// 月份。
  IntColumn get month => integer().nullable()();

  /// 日。
  IntColumn get day => integer().nullable()();

  /// 头像 URL。
  TextColumn get avatarUrl => text().nullable()();

  /// 来源。
  TextColumn get source => text()();

  /// 上游 ID。
  TextColumn get sourceId => text()();

  /// 抓取时间（epoch ms）。
  IntColumn get fetchedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// 应用设置表（KV）。
@DataClassName('AppSettingRow')
class AppSettings extends Table {
  /// 键。
  TextColumn get key => text()();

  /// 值（统一存字符串，读取时按类型解析）。
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}
/// 备忘录。
///
/// ═══════════════════════════════════════════════════════════════
///  与日记的区别
/// ═══════════════════════════════════════════════════════════════
///
/// · 日记是**按日期组织**的流水，一天一篇，有心情标签
/// · 备忘录是**待办/便签**，有完成状态、可设定提醒时间
///
/// 二者数据模型相近但用途不同，混在一起会让两边都变复杂，
/// 所以单独建表。
class Memos extends Table {
  /// 主键。
  IntColumn get id => integer().autoIncrement()();

  /// 标题（可空，无标题时列表显示正文首行）。
  TextColumn get title => text().nullable()();

  /// 正文。
  TextColumn get content => text().withDefault(const Constant(''))();

  /// 是否已完成。
  ///
  /// 默认 false。完成的条目在列表里置底并加删除线。
  BoolColumn get isDone => boolean().withDefault(const Constant(false))();

  /// 是否置顶。
  BoolColumn get isPinned => boolean().withDefault(const Constant(false))();

  /// 提醒时间（epoch ms）。
  ///
  /// 为 null 表示不提醒。设定后会作为本地通知排程。
  IntColumn get remindAt => integer().nullable()();

  /// 创建时间（epoch ms）。
  IntColumn get createdAt => integer()();

  /// 最后修改时间（epoch ms）。
  IntColumn get updatedAt => integer()();
}