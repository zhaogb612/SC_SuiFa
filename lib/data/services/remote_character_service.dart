/// 线上角色搜索（兜底）。
///
/// ═══════════════════════════════════════════════════════════════
///  何时使用
/// ═══════════════════════════════════════════════════════════════
///
/// 本地数据集约 600 条（500 热门 + 100 经典），覆盖大部分常见查询。
/// 用户搜索的关键字若在本地**完全无结果**，才走线上。
///
/// ═══════════════════════════════════════════════════════════════
///  为什么需要「转换关键词」这一步
/// ═══════════════════════════════════════════════════════════════
///
/// P0 实测（见 scripts/api-samples/P0-验证报告.md）确认：
/// AniList 的 `search` 参数**只匹配罗马音/英文**。
/// 传入中文「雷姆」或日文「レム」都会退化为返回热门角色
/// （五条悟、利威尔等），完全无法使用。
///
/// 因此线上搜索的策略是：
///   1. 先用本地数据集的索引做「别名 → 罗马音」映射
///      （即使本地没这条记录，同一角色的别名也可能被其他记录收录）
///   2. 若映射失败，直接把用户输入当罗马音试一次
///   3. 结果里**过滤掉**与关键词毫无相似度的条目
///
/// 第 3 步很关键——AniList 在匹配失败时会静默返回无关的热门角色，
/// 不过滤的话用户输入「雷姆」会看到「五条悟」，比「没找到」更糟。
library;

import 'dart:convert';
import 'dart:io';

import 'character_dataset.dart';

/// 线上搜索的结果。
class RemoteSearchResult {
  /// 创建结果。
  const RemoteSearchResult({
    required this.records,
    required this.queryUsed,
    this.error,
    this.wasFiltered = false,
  });

  /// 匹配到的角色。
  final List<CharacterRecord> records;

  /// 实际发给服务器的查询词（可能是转换后的罗马音）。
  final String queryUsed;

  /// 错误信息。
  final String? error;

  /// 是否因为结果不相关而被过滤。
  final bool wasFiltered;

  /// 是否为空结果。
  bool get isEmpty => records.isEmpty;
}

/// 线上搜索服务接口。
abstract interface class RemoteCharacterService {
  /// 搜索角色。
  ///
  /// [keyword] 是用户输入（可能是中文、日文或罗马音）。
  /// [localDataset] 用于把中文/日文转成 AniList 能识别的罗马音。
  Future<RemoteSearchResult> search(
    String keyword, {
    CharacterDataset? localDataset,
  });
}

/// 基于 AniList 的实现。
class AniListSearchService implements RemoteCharacterService {
  /// 创建服务。
  const AniListSearchService({HttpClient? client}) : _client = client;

  final HttpClient? _client;

  /// 单次请求超时。
  static const Duration _timeout = Duration(seconds: 15);

  @override
  Future<RemoteSearchResult> search(
    String keyword, {
    CharacterDataset? localDataset,
  }) async {
    final trimmed = keyword.trim();
    if (trimmed.isEmpty) {
      return const RemoteSearchResult(records: [], queryUsed: '');
    }

    // 1. 先把关键词转成 AniList 能识别的形式
    final candidates = _buildQueryCandidates(trimmed, localDataset);

    final client = _client ?? HttpClient();
    client.connectionTimeout = _timeout;

    try {
      for (final query in candidates) {
        final result = await _query(client, query);

        if (result.error != null) {
          return RemoteSearchResult(
            records: const [],
            queryUsed: query,
            error: result.error,
          );
        }

        if (result.records.isEmpty) continue;

        // 2. 过滤无关结果。
        // AniList 匹配失败时会返回热门角色，必须剔除。
        final relevant = result.records.where((r) {
          return _isRelevant(r, trimmed, query);
        }).toList();

        if (relevant.isNotEmpty) {
          return RemoteSearchResult(
            records: relevant,
            queryUsed: query,
            wasFiltered: relevant.length < result.records.length,
          );
        }
      }

      // 所有候选词都没找到相关结果
      return RemoteSearchResult(
        records: const [],
        queryUsed: candidates.isEmpty ? trimmed : candidates.first,
        wasFiltered: true,
      );
    } finally {
      if (_client == null) client.close();
    }
  }

  /// 构造候选查询词。
  ///
  /// 顺序：
  /// 1. 若本地数据集能把中文/日文映射到罗马音，优先用那个
  /// 2. 原始输入（可能是罗马音）
  /// 3. 若输入含非 ASCII 字符且前两步失败，尝试去掉中文部分
  static List<String> _buildQueryCandidates(
    String keyword,
    CharacterDataset? dataset,
  ) {
    final out = <String>[];

    // 从本地数据集里找同义名
    if (dataset != null) {
      final mapped = _lookupRomaji(keyword, dataset);
      if (mapped != null && mapped.isNotEmpty) out.add(mapped);
    }

    out.add(keyword);

    // 去重
    final seen = <String>{};
    return out.where((q) => seen.add(q.toLowerCase())).toList();
  }

  /// 在本地数据集中查找与 [keyword] 匹配的记录的罗马音。
  ///
  /// 例如用户输入「蕾姆」（别名），本地若有「雷姆」这条记录
  /// （nameOriginal = "Rem"），就返回 "Rem"。
  static String? _lookupRomaji(String keyword, CharacterDataset dataset) {
    // 先用数据集自身的搜索能力找候选
    final hits = dataset.search(keyword, limit: 5);
    if (hits.isEmpty) return null;

    // 取第一个有罗马音的
    for (final h in hits) {
      final romaji = h.nameOriginal;
      if (romaji != null && romaji.isNotEmpty && _isAscii(romaji)) {
        return romaji;
      }
    }
    return null;
  }

  /// 判断结果是否与关键词相关。
  ///
  /// 规则：结果的任一名称（full/native/别名）必须与关键词
  /// 有实质重叠。这里用「关键词作子串」或「首字母缩写匹配」判断。
  static bool _isRelevant(
    CharacterRecord record,
    String keyword,
    String queryUsed,
  ) {
    final kw = keyword.toLowerCase().trim();
    final q = queryUsed.toLowerCase().trim();

    // 精确或子串匹配（对罗马音查询最有效）
    for (final name in record.allNames) {
      final n = name.toLowerCase();
      if (n.contains(kw) || kw.contains(n)) return true;
      if (q.isNotEmpty && (n.contains(q) || q.contains(n))) return true;
    }

    // 退一步：首字母缩写匹配（如 "lm" → "Levi" 不算，
    // 但 "hs" → "Hatsune" 应算）。
    // 这里做得保守，避免误判。
    if (q.length >= 2 && _isAscii(q)) {
      final initials = _initialsOf(record.nameOriginal ?? record.name);
      if (initials.isNotEmpty && initials.startsWith(q)) return true;
    }

    return false;
  }

  static String _initialsOf(String text) {
    final parts = text
        .split(RegExp(r'[\s\-_.]+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '';
    if (parts.length == 1) return text.toLowerCase();
    return parts.map((p) => p[0].toLowerCase()).join();
  }

  static bool _isAscii(String s) =>
      s.codeUnits.every((c) => c < 128);

  /// 执行一次 GraphQL 查询。
  Future<RemoteSearchResult> _query(HttpClient client, String keyword) async {
    const query = r'''
      query ($search: String) {
        Page(page: 1, perPage: 12) {
          characters(search: $search, sort: SEARCH_MATCH) {
            id
            name { full native alternative }
            dateOfBirth { month day }
            image { large }
            favourites
          }
        }
      }
    ''';

    final req = await client.postUrl(
      Uri.parse('https://graphql.anilist.co'),
    );
    req.headers
      ..set('Content-Type', 'application/json')
      ..set('Accept', 'application/json');
    req.write(jsonEncode({
      'query': query,
      'variables': {'search': keyword},
    }));

    final resp = await req.close();

    if (resp.statusCode == 429) {
      await resp.drain<void>();
      return const RemoteSearchResult(
        records: [],
        queryUsed: '',
        error: '请求过于频繁，请稍后再试',
      );
    }

    final body = await resp.transform(utf8.decoder).join();

    if (resp.statusCode != 200) {
      return RemoteSearchResult(
        records: const [],
        queryUsed: keyword,
        error: '服务器返回 ${resp.statusCode}',
      );
    }

    final decoded = jsonDecode(body) as Map<String, dynamic>;
    final chars = decoded['data']?['Page']?['characters'] as List?;
    if (chars == null) {
      return RemoteSearchResult(
        records: const [],
        queryUsed: keyword,
      );
    }

    final records = <CharacterRecord>[];
    for (final c in chars) {
      final dob = c['dateOfBirth'];
      if (dob == null) continue;

      final month = dob['month'] as int?;
      final day = dob['day'] as int?;
      if (month == null || day == null) continue;
      if (month < 1 || month > 12 || day < 1 || day > 31) continue;

      final names = c['name'];
      final full = names['full'] as String?;
      final native = names['native'] as String?;
      if (full == null && native == null) continue;

      final alternatives = names['alternative'];
      final aliases = <String>[];
      if (alternatives is List) {
        for (final a in alternatives) {
          if (a is String && a.trim().isNotEmpty) aliases.add(a.trim());
        }
      }

      records.add(
        CharacterRecord(
          id: 'anilist:${c['id']}',
          source: 'anilist',
          sourceId: '${c['id']}',
          name: full ?? native!,
          nameNative: native,
          nameOriginal: full,
          aliases: aliases,
          month: month,
          day: day,
          avatar: c['image']?['large'] as String?,
        ),
      );
    }

    return RemoteSearchResult(records: records, queryUsed: keyword);
  }
}
