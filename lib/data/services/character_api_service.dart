/// 远程角色数据 API 客户端。
///
/// 封装 Bangumi / AniList / Jikan 三个数据源，
/// 对外只暴露统一的 [searchCharacters] 方法。
///
/// **当前为骨架**：接口与降级策略已定义，具体解析逻辑待 P2/P0 阶段实现。
///
/// 详细规格见 `docs/03-数据接口规格.md`。
library;

/// 一个来自远程数据源的角色。
class RemoteCharacter {
  /// 创建远程角色记录。
  const RemoteCharacter({
    required this.id,
    required this.name,
    required this.source,
    required this.sourceId,
    this.nameOriginal,
    this.aliases = const [],
    this.month,
    this.day,
    this.avatarUrl,
  });

  /// 复合 ID，如 `'bgm:12345'`。
  final String id;

  /// 名称（中文优先）。
  final String name;

  /// 数据来源标识：`'bgm'` / `'anilist'` / `'jikan'`。
  final String source;

  /// 上游 ID。
  final String sourceId;

  /// 原名。
  final String? nameOriginal;

  /// 别名。
  final List<String> aliases;

  /// 出生月份。可能为空（该角色无生日设定）。
  final int? month;

  /// 出生日。
  final int? day;

  /// 头像地址。
  final String? avatarUrl;

  /// 是否有可用的生日数据。
  ///
  /// 无生日的角色不应被加入生日簿。
  bool get hasBirthday => month != null && day != null;
}

/// 远程角色数据服务。
abstract interface class CharacterApiService {
  /// 按关键字搜索角色。
  ///
  /// 降级顺序：Bangumi → AniList → Jikan。
  /// 某源返回空或失败时自动尝试下一源。
  ///
  /// [limit] 为每个源的期望返回条数。
  Future<List<RemoteCharacter>> searchCharacters(
    String keyword, {
    int limit = 10,
  });
}

/// 默认实现（骨架）。
///
/// TODO(P2): 实现三个源的实际请求与解析。
/// 关键约束（见 docs/03-数据接口规格.md）：
///   · Bangumi 必须设置可识别的 User-Agent
///   · AniList 当前实际限流 30 次/分钟，必须串行 + 退避
///   · AniList 必须传 isAdult: false，并在客户端二次过滤
///   · Jikan 的 birthday 是英文月份字符串，需解析
///   · 所有源都可能返回无生日的角色，需过滤
class DefaultCharacterApiService implements CharacterApiService {
  /// 创建服务实例。
  DefaultCharacterApiService();

  @override
  Future<List<RemoteCharacter>> searchCharacters(
    String keyword, {
    int limit = 10,
  }) async {
    // TODO(P2): 依次尝试三个数据源
    // final bgm = await _searchBangumi(keyword, limit);
    // if (bgm.isNotEmpty) return bgm;
    // final anilist = await _searchAniList(keyword, limit);
    // if (anilist.isNotEmpty) return anilist;
    // return _searchJikan(keyword, limit);
    throw UnimplementedError(
      'DefaultCharacterApiService 将在 P2 阶段实现。'
      '在此之前请使用内置数据集（assets/data/characters.json）。',
    );
  }
}
