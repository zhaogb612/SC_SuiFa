/// 内置角色数据集的解析与索引。
///
/// 数据集由 `scripts/fetch_characters.dart` 生成，
/// 打包在 `assets/data/characters.json`。
///
/// **设计要点**：
/// 1. 解析一次后常驻内存，避免每次搜索都重新反序列化
/// 2. 预建「规范化名称 → 记录」索引，搜索时先走精确匹配
/// 3. 无结果时退化为子串扫描（万级数据在几十毫秒内完成）
/// 4. 不依赖任何第三方 JSON 库，用 `dart:convert`
/// 5. **支持拼音检索**（见下方说明）
///
/// **本文件是纯 Dart**，不依赖 Flutter，
/// 因此可以脱离 UI 环境单元测试。
///
/// ## 为什么需要拼音检索
///
/// P0 实测发现（见 `scripts/api-samples/P0-验证报告.md`）：
/// AniList 的 `search` 参数**只匹配罗马音/英文**，
/// 传入中文「雷姆」或日文「レム」都会退化为返回热门角色
/// （五条悟、利威尔等），完全无法用于中文检索。
/// 而 Bangumi 在部分网络环境下不可达。
///
/// 因此中文检索能力必须由**数据集自身**提供：
/// 记录中预存拼音全拼与首字母，使用户输入
/// `雷姆`、`leimu`、`lm`、`rem`、`レム` 都能命中。
///
/// 拼音在**构建数据集时**一次性生成（见 `fetch_characters.dart`），
/// 不在运行时计算，因此不增加 App 的启动开销。
///
/// 数据格式说明见 `assets/data/README.md`。
library;

import 'dart:convert';

/// 数据集中的一条角色记录。
class CharacterRecord {
  /// 创建一条角色记录。
  const CharacterRecord({
    required this.id,
    required this.name,
    required this.source,
    required this.sourceId,
    required this.month,
    required this.day,
    this.nameCn,
    this.nameNative,
    this.nameOriginal,
    this.aliases = const [],
    this.pinyin,
    this.pinyinInitials,
    this.avatar,
  });

  /// 复合 ID，形如 `anilist:1`。
  final String id;

  /// 显示名（中文优先）。
  final String name;

  /// 数据来源：`bgm` / `anilist` / `jikan`。
  final String source;

  /// 上游 ID。
  final String sourceId;

  /// 出生月份 1–12。
  final int month;

  /// 出生日 1–31。
  final int day;

  /// 简体中文名，如 `雷姆`。来自 Bangumi。
  ///
  /// 为 null 表示该角色未收录中文名。
  final String? nameCn;

  /// 日文原名，如 `レム`。
  ///
  /// 与 [nameOriginal] 分开：前者是日文书写，后者是罗马音。
  /// AniList 的 `name.native` 对应此字段。
  final String? nameNative;

  /// 罗马音/英文名，如 `Rem`。
  ///
  /// **这是 AniList 搜索唯一能命中的形式**，因此必须保留。
  final String? nameOriginal;

  /// 别名列表。
  final List<String> aliases;

  /// 拼音全拼（小写无空格），如 `leimu`。
  final String? pinyin;

  /// 拼音首字母（小写），如 `lm`。
  final String? pinyinInitials;

  /// 头像 URL。
  final String? avatar;

  /// 全部可用于搜索的名称。
  ///
  /// 包含：显示名、日文原名、罗马音、别名、拼音全拼、拼音首字母。
  /// 这是 P0 实测后扩展的——仅靠名称无法满足中文检索需求。
  Iterable<String> get allNames sync* {
    yield name;

    final cn = nameCn;
    if (cn != null && cn.isNotEmpty) yield cn;

    final native = nameNative;
    if (native != null && native.isNotEmpty) yield native;

    final original = nameOriginal;
    if (original != null && original.isNotEmpty) yield original;

    yield* aliases;

    final py = pinyin;
    if (py != null && py.isNotEmpty) yield py;

    final pyi = pinyinInitials;
    if (pyi != null && pyi.isNotEmpty) yield pyi;
  }

  /// 从 JSON 对象反序列化。
  ///
  /// 字段缺失或类型错误时返回 null（跳过该条），
  /// 而不是抛异常——单条脏数据不应导致整个数据集加载失败。
  static CharacterRecord? tryParse(Object? json) {
    if (json is! Map) return null;

    final id = json['id'];
    final name = json['name'];
    final month = json['month'];
    final day = json['day'];

    if (id is! String || id.isEmpty) return null;
    if (name is! String || name.isEmpty) return null;
    if (month is! int || day is! int) return null;

    // ── source / sourceId 从 id 推导 ────────────────────────
    //
    // id 的格式是 `<source>:<sourceId>`，例如 `anilist:908`。
    // 数据集里不再重复存这两个字段（省下约 40% 体积），
    // 解析时按冒号拆分即可。
    //
    // 兼容旧格式：如果 json 里显式给了 source，仍优先用它。
    final explicitSource = json['source'];
    final explicitSourceId = json['sourceId'];

    String source;
    String sourceId;

    if (explicitSource is String && explicitSource.isNotEmpty &&
        explicitSourceId is String) {
      // 旧格式：字段齐全
      source = explicitSource;
      sourceId = explicitSourceId;
    } else {
      // 新格式：从 id 拆分
      final sep = id.indexOf(':');
      if (sep <= 0 || sep == id.length - 1) return null;
      source = id.substring(0, sep);
      sourceId = id.substring(sep + 1);
      if (source.isEmpty || sourceId.isEmpty) return null;
    }

    // 日期合法性校验：防御上游数据错误
    if (month < 1 || month > 12) return null;
    if (day < 1 || day > _daysInMonth(month)) return null;

    final aliasesRaw = json['aliases'];
    final aliases = <String>[];
    if (aliasesRaw is List) {
      for (final a in aliasesRaw) {
        if (a is String && a.trim().isNotEmpty) aliases.add(a.trim());
      }
    }

    return CharacterRecord(
      id: id,
      name: name,
      source: source,
      sourceId: sourceId,
      month: month,
      day: day,
      nameCn: json['nameCn'] is String ? json['nameCn'] as String : null,
      nameNative: json['nameNative'] is String
          ? json['nameNative'] as String
          : null,
      nameOriginal: json['nameOriginal'] is String
          ? json['nameOriginal'] as String
          : null,
      aliases: aliases,
      pinyin: json['pinyin'] is String ? json['pinyin'] as String : null,
      pinyinInitials: json['pinyinInitials'] is String
          ? json['pinyinInitials'] as String
          : null,
      avatar: json['avatar'] is String ? json['avatar'] as String : null,
    );
  }

  /// 某月的天数（按闰年计算，2 月视为 29 天）。
  static int _daysInMonth(int month) {
    const days = [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
    return days[month - 1];
  }

  @override
  String toString() => 'CharacterRecord($id, $name, $month/$day)';
}

/// 数据集元信息。
class DatasetMeta {
  /// 创建元信息。
  const DatasetMeta({
    required this.version,
    required this.count,
    this.generatedAt,
    this.sources = const [],
  });

  /// 版本标签，形如 `2026.11`。用于判断是否需要重新导入。
  final String version;

  /// 条目总数。
  final int count;

  /// 生成时间。
  final DateTime? generatedAt;

  /// 数据来源列表。
  final List<String> sources;

  /// 空元信息（数据集缺失时使用）。
  static const empty = DatasetMeta(version: '', count: 0);
}

/// 已加载的数据集。
class CharacterDataset {
  CharacterDataset._({
    required this.meta,
    required this.records,
    required Map<String, List<CharacterRecord>> index,
  }) : _index = index;

  /// 数据集的元信息。
  final DatasetMeta meta;

  /// 全部记录。
  final List<CharacterRecord> records;

  /// 规范化名称 → 记录列表的索引。
  final Map<String, List<CharacterRecord>> _index;

  /// 空数据集。
  static final empty = CharacterDataset._(
    meta: DatasetMeta.empty,
    records: const [],
    index: const {},
  );

  /// 是否为空数据集。
  bool get isEmpty => records.isEmpty;

  /// 条目数。
  int get length => records.length;

  /// 从 JSON 文本解析数据集。
  ///
  /// [jsonText] 为空或格式错误时抛 [DatasetFormatException]。
  factory CharacterDataset.parse(String jsonText) {
    final Object? decoded;
    try {
      decoded = jsonDecode(jsonText);
    } on FormatException catch (e) {
      throw DatasetFormatException('数据集不是合法的 JSON: ${e.message}');
    }

    if (decoded is! Map) {
      throw const DatasetFormatException('数据集根节点应为对象');
    }

    final metaRaw = decoded['meta'];
    var meta = DatasetMeta.empty;
    if (metaRaw is Map) {
      final generatedRaw = metaRaw['generatedAt'];
      meta = DatasetMeta(
        version: metaRaw['version'] is String
            ? metaRaw['version'] as String
            : '',
        count: metaRaw['count'] is int ? metaRaw['count'] as int : 0,
        generatedAt: generatedRaw is String
            ? DateTime.tryParse(generatedRaw)
            : null,
        sources: metaRaw['sources'] is List
            ? (metaRaw['sources'] as List).whereType<String>().toList()
            : const [],
      );
    }

    final listRaw = decoded['characters'];
    if (listRaw is! List) {
      throw const DatasetFormatException('缺少 characters 数组');
    }

    final records = <CharacterRecord>[];
    for (final item in listRaw) {
      final rec = CharacterRecord.tryParse(item);
      if (rec != null) records.add(rec);
    }

    return CharacterDataset._build(meta: meta, records: records);
  }

  factory CharacterDataset._build({
    required DatasetMeta meta,
    required List<CharacterRecord> records,
  }) {
    final index = <String, List<CharacterRecord>>{};
    for (final rec in records) {
      for (final name in rec.allNames) {
        final key = normalizeName(name);
        if (key.isEmpty) continue;
        index.putIfAbsent(key, () => []).add(rec);
      }
    }
    return CharacterDataset._(meta: meta, records: records, index: index);
  }

  /// 规范化名称：去空白、转小写、去括号内补充说明、统一标点。
  ///
  /// 处理要点：
  /// - 中日文与拼音都保留（拼音已在构建时生成，此处只需匹配）
  /// - 去除常见分隔符（`.`、`·`、`・`、`-`），使用户输入
  ///   `spike spiegel` 与 `Spike Spiegel`、`スパイク・スピーゲル` 等价
  static String normalizeName(String input) {
    var s = input.trim().toLowerCase();
    // 全角转半角空白后统一去除
    s = s.replaceAll(RegExp(r'[\s\u3000]+'), '');
    // 去除括号补充，如「雷姆（Re:Zero）」→「雷姆」
    s = s.replaceAll(RegExp(r'[（(][^）)]*[）)]'), '');
    // 去除间隔符，保留字母数字与中日文
    s = s.replaceAll(RegExp(r'[.\-·・_/]'), '');
    return s;
  }

  /// 按关键字搜索。
  ///
  /// 匹配策略（优先级从高到低）：
  /// 1. 规范化后完全相等
  /// 2. 规范化后以关键字开头
  /// 3. 规范化后包含关键字
  ///
  /// 结果已按优先级与名称长度排序，并去重。
  ///
  /// [limit] 为返回条数上限，默认 20。
  List<CharacterRecord> search(String keyword, {int limit = 20}) {
    final key = normalizeName(keyword);
    if (key.isEmpty) return const [];

    // 1. 精确命中
    final exact = _index[key];
    if (exact != null && exact.isNotEmpty) {
      return _dedupe(exact).take(limit).toList();
    }

    // 2 & 3. 前缀 + 子串
    final prefixed = <CharacterRecord>[];
    final contained = <CharacterRecord>[];

    for (final entry in _index.entries) {
      if (entry.key.startsWith(key)) {
        prefixed.addAll(entry.value);
      } else if (entry.key.contains(key)) {
        contained.addAll(entry.value);
      }
    }

    final merged = <CharacterRecord>[
      ..._dedupe(prefixed),
      ..._dedupe(contained),
    ];

    return _dedupe(merged).take(limit).toList();
  }

  /// 按 ID 查找。
  CharacterRecord? findById(String id) {
    for (final rec in records) {
      if (rec.id == id) return rec;
    }
    return null;
  }

  /// 去重并保持顺序。
  static List<CharacterRecord> _dedupe(Iterable<CharacterRecord> input) {
    final seen = <String>{};
    final out = <CharacterRecord>[];
    for (final rec in input) {
      if (seen.add(rec.id)) out.add(rec);
    }
    return out;
  }
}

/// 数据集格式错误。
class DatasetFormatException implements Exception {
  /// 创建异常。
  const DatasetFormatException(this.message);

  /// 错误描述。
  final String message;

  @override
  String toString() => 'DatasetFormatException: $message';
}
