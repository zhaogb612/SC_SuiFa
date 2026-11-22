/// 人物的领域模型。
///
/// **纯 Dart**：本文件不得 import `package:flutter/*`，
/// 以保证领域逻辑可脱离 UI 环境测试。
///
/// 对应数据表 `persons`，见 `docs/09-数据模型.md`。
library;

/// 人物的类型。
enum PersonKind {
  /// 动漫角色。
  anime,

  /// 现实中的联系人。
  real,
}

/// 数据的来源。
enum PersonSource {
  /// 来自 Bangumi。
  bgm,

  /// 来自 AniList。
  anilist,

  /// 来自 Jikan（MyAnimeList 镜像）。
  jikan,

  /// 用户手动录入。
  manual,
}

/// 一个人物：动漫角色或现实联系人。
///
/// 使用不可变对象 + [copyWith] 更新，避免共享可变状态带来的隐患。
class Person {
  /// 创建一个人物。
  ///
  /// ═══════════════════════════════════════════════════════════
  ///  ⚠️ 生日必须合法
  /// ═══════════════════════════════════════════════════════════
  ///
  /// [birthMonth] 必须在 1–12，[birthDay] 必须在该月的有效天数内。
  ///
  /// 为什么在构造函数里断言：
  /// 曾有 bug——线上搜索为了速度，先用 `month: 0, day: 0` 占位返回，
  /// 用户点击时再补详情。但如果补详情失败（网络问题、该角色
  /// 在数据源里没有生日），0 就被当成真实生日存进了数据库，
  /// 首页显示「0 月 0 日」。
  ///
  /// 加断言后，这种坏数据在**构造时就会崩溃**，
  /// 而不会悄悄污染数据库。开发期能立刻发现问题，
  /// 发布版会跳过断言但仍由上层校验兜底。
  const Person({
    required this.id,
    required this.kind,
    required this.displayName,
    required this.birthMonth,
    required this.birthDay,
    required this.createdAt,
    required this.updatedAt,
    this.originalName,
    this.aliases = const [],
    this.avatarPath,
    this.avatarUrl,
    this.source = PersonSource.manual,
    this.sourceId,
    this.birthYear,
    this.isFavorite = false,
    this.note,
  })  : assert(
          birthMonth >= 1 && birthMonth <= 12,
          '出生月份必须在 1–12，收到的是 $birthMonth',
        ),
        assert(
          birthDay >= 1 && birthDay <= 31,
          '出生日必须在 1–31，收到的是 $birthDay',
        );

  /// 生日是否合法（用于运行时校验，尤其是从外部数据导入时）。
  ///
  /// 与构造函数的 assert 互补：assert 只在 debug 生效，
  /// 这个方法用于 release 版的数据校验。
  static bool isValidDate(int month, int day) {
    if (month < 1 || month > 12) return false;
    const days = [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
    return day >= 1 && day <= days[month - 1];
  }

  /// 主键。
  final int id;

  /// 类型：动漫角色或现实联系人。
  final PersonKind kind;

  /// 显示名（中文优先）。
  final String displayName;

  /// 出生月份，1–12。
  final int birthMonth;

  /// 出生日，1–31。
  final int birthDay;

  /// 创建时间。
  final DateTime createdAt;

  /// 最后修改时间。
  final DateTime updatedAt;

  /// 原名（日文或罗马音）。
  final String? originalName;

  /// 别名列表，用于搜索匹配。
  final List<String> aliases;

  /// 本地头像文件路径。
  final String? avatarPath;

  /// 远程头像地址。
  final String? avatarUrl;

  /// 数据来源。
  final PersonSource source;

  /// 上游 ID。
  final String? sourceId;

  /// 出生年份。动漫角色通常为 null。
  final int? birthYear;

  /// 是否收藏（列表置顶）。
  final bool isFavorite;

  /// 用户备注。
  final String? note;

  /// 「月-日」格式化字符串，如 `2 月 2 日`。
  String get birthdayLabel => '$birthMonth 月 $birthDay 日';

  /// 是否在 2 月 29 日出生。
  bool get isLeapDayBirthday => birthMonth == 2 && birthDay == 29;

  /// 复制并修改部分字段。
  Person copyWith({
    int? id,
    PersonKind? kind,
    String? displayName,
    int? birthMonth,
    int? birthDay,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? originalName,
    List<String>? aliases,
    String? avatarPath,
    String? avatarUrl,
    PersonSource? source,
    String? sourceId,
    int? birthYear,
    bool? isFavorite,
    String? note,
  }) {
    return Person(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      displayName: displayName ?? this.displayName,
      birthMonth: birthMonth ?? this.birthMonth,
      birthDay: birthDay ?? this.birthDay,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      originalName: originalName ?? this.originalName,
      aliases: aliases ?? this.aliases,
      avatarPath: avatarPath ?? this.avatarPath,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      source: source ?? this.source,
      sourceId: sourceId ?? this.sourceId,
      birthYear: birthYear ?? this.birthYear,
      isFavorite: isFavorite ?? this.isFavorite,
      note: note ?? this.note,
    );
  }

  @override
  String toString() =>
      'Person(id: $id, name: $displayName, birthday: $birthdayLabel)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is Person && other.id == id);

  @override
  int get hashCode => id.hashCode;
}
