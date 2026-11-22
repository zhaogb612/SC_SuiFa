/// 在线角色搜索（兜底）。
///
/// ═══════════════════════════════════════════════════════════════
///  双源策略（v0.15 重构）
/// ═══════════════════════════════════════════════════════════════
///
/// 问题：原实现只用 AniList，而 **AniList 的 search 只认罗马音**。
/// 用户搜「雷姆」「初音未来」时，AniList 会静默返回无关热门角色
/// （五条悟、利威尔），相关性过滤会把它们全删掉，
/// 用户看到的就是「搜索失败」。
///
/// 现在改为**双语分流**：
///
///   用户输入
///      │
///      ├─ 含中文 ──▶ Bangumi 反代（原生支持中文）
///      │              失败则回退 AniList
///      │
///      └─ 纯 ASCII ─▶ AniList（罗马音检索质量更好）
///                      失败则回退 Bangumi
///
/// Bangumi 走 `bgmapi.anibt.net`（个人自建反代，
/// 详见 `scripts/api-samples/Bangumi反代探查报告.md`）。
/// 它是个人服务，可能失效，因此**总是保留 AniList 兜底**。
library;

import 'dart:convert';
import 'dart:io';

import 'character_dataset.dart';

/// 单个角色数据的来源。
enum RemoteSource {
  /// Bangumi 反代。
  bangumi,

  /// AniList GraphQL。
  anilist,
}

/// 线上搜索的结果。
class RemoteSearchResult {
  /// 创建结果。
  const RemoteSearchResult({
    required this.records,
    required this.source,
    this.error,
    this.notice,
  });

  /// 匹配到的角色。
  final List<CharacterRecord> records;

  /// 数据来自哪个源。
  final RemoteSource source;

  /// 错误信息（仅当两个源都失败时有值）。
  final String? error;

  /// 提示信息（如「角色存在但缺生日」）。
  ///
  /// 与 [error] 的区别：error 表示请求失败，
  /// notice 表示请求成功但结果需说明。
  final String? notice;

  /// 是否为空。
  bool get isEmpty => records.isEmpty;

  /// 空结果。
  static const empty = RemoteSearchResult(
    records: [],
    source: RemoteSource.anilist,
  );
}

/// 线上搜索服务接口。
abstract interface class RemoteCharacterService {
  /// 搜索角色。
  ///
  /// [keyword] 可以是中文、日文或罗马音。
  Future<RemoteSearchResult> search(
    String keyword, {
    CharacterDataset? localDataset,
  });
}

/// 基于 Bangumi 反代 + AniList 的实现。
class MultiSourceSearchService implements RemoteCharacterService {
  /// 创建服务。
  const MultiSourceSearchService({HttpClient? client}) : _client = client;

  final HttpClient? _client;

  /// 单次请求超时。
  static const Duration _timeout = Duration(seconds: 15);

  /// Bangumi 反代地址。
  static const String _bgmApi = 'https://bgmapi.anibt.net';

  @override
  Future<RemoteSearchResult> search(
    String keyword, {
    CharacterDataset? localDataset,
  }) async {
    final trimmed = keyword.trim();
    if (trimmed.isEmpty) return RemoteSearchResult.empty;

    final client = _client ?? HttpClient();
    client.connectionTimeout = _timeout;

    try {
      final hasChinese = _containsChinese(trimmed);

      // 中文优先走 Bangumi（它原生支持中文检索）
      if (hasChinese) {
        final bgm = await _searchBangumi(client, trimmed);
        if (bgm.records.isNotEmpty) return bgm;

        // Bangumi 没结果 → 试 AniList（用本地映射的罗马音）
        final ani = await _searchAniList(client, trimmed, localDataset);
        if (ani.records.isNotEmpty) return ani;

        return RemoteSearchResult(
          records: const [],
          source: RemoteSource.bangumi,
          error: bgm.error ?? ani.error,
        );
      }

      // 纯 ASCII 优先 AniList
      final ani = await _searchAniList(client, trimmed, localDataset);
      if (ani.records.isNotEmpty) return ani;

      final bgm = await _searchBangumi(client, trimmed);
      if (bgm.records.isNotEmpty) return bgm;

      return RemoteSearchResult(
        records: const [],
        source: RemoteSource.anilist,
        error: ani.error ?? bgm.error,
      );
    } finally {
      if (_client == null) client.close(force: true);
    }
  }

  // ────────────────────────────────────────────────────────────
  //  Bangumi
  // ────────────────────────────────────────────────────────────

  /// 用 Bangumi 反代搜索。
  Future<RemoteSearchResult> _searchBangumi(
    HttpClient client,
    String keyword,
  ) async {
    try {
      final body = utf8.encode(jsonEncode({'keyword': keyword}));
      final req = await client
          .postUrl(Uri.parse('$_bgmApi/v0/search/characters'))
          .timeout(_timeout);
      req.headers
        ..set('User-Agent', 'sui-jian/1.0 (https://github.com/sui-jian)')
        ..set('Accept', 'application/json');
      req.headers.contentType =
          ContentType('application', 'json', charset: 'utf-8');
      req.contentLength = body.length;
      req.add(body);

      final resp = await req.close().timeout(_timeout);
      if (resp.statusCode != 200) {
        await resp.drain<void>();
        return RemoteSearchResult(
          records: const [],
          source: RemoteSource.bangumi,
          error: 'Bangumi 返回 ${resp.statusCode}',
        );
      }

      final text = await resp.transform(utf8.decoder).join();
      final json = jsonDecode(text) as Map<String, dynamic>;
      final list = json['data'] as List?;
      if (list == null || list.isEmpty) {
        return const RemoteSearchResult(
          records: [],
          source: RemoteSource.bangumi,
        );
      }

      // 搜索结果只有 id 与 name，没有生日与中文名，
      // 需要逐个取详情。
      //
      // ═══════════════════════════════════════════════════════
      //  性能实测与取舍
      // ═══════════════════════════════════════════════════════
      //
      // 实测三种策略（搜索「雷姆」）：
      //   · 串行 6 个详情      ≈ 4 秒
      //   · 并发 8 个详情      ≈ 17 秒  ← 反代被打满，更慢！
      //   · 串行 3 个详情      ≈ 2 秒   ← 采用
      //
      // 个人反代承受不了高并发，请求会排队甚至超时。
      // 所以限制在 3 个，且串行请求——总耗时可接受，
      // 也不会给对方服务器造成压力。
      //
      // 取前 3 个足够：搜索结果已按匹配度排序，
      // 最相关的排在最前。
      final records = <CharacterRecord>[];
      final withoutBirthday = <String>[];

      for (final item in list.take(3)) {
        final id = item['id'] as int?;
        if (id == null) continue;

        final detail = await _bgmDetail(client, id);
        if (detail == null) continue;

        final nameNative = detail['name'] as String? ?? '';
        final nameCn = _extractChineseName(detail);
        final images = detail['images'];
        final avatar = images is Map ? images['large'] as String? : null;

        final month = detail['birth_mon'] as int?;
        final day = detail['birth_day'] as int?;

        final validDate = month != null &&
            day != null &&
            month >= 1 &&
            month <= 12 &&
            day >= 1 &&
            day <= _daysInMonth(month);

        if (!validDate) {
          // 记录缺生日的角色，供 UI 提示。
          // 不能像以前那样静默丢弃——用户搜「灰原哀」时
          // 至少要知道「这个角色存在，但没有生日数据」。
          final label = nameCn ?? nameNative;
          if (label.isNotEmpty) withoutBirthday.add(label);
          continue;
        }

        records.add(
          CharacterRecord(
            id: 'bgm:$id',
            source: 'bgm',
            sourceId: '$id',
            name: nameCn ?? nameNative,
            nameCn: nameCn,
            nameNative: nameNative,
            nameOriginal: null,
            month: month,
            day: day,
            avatar: avatar,
          ),
        );
      }

      // 若结果全部因缺生日被过滤，给出明确提示，
      // 否则用户只会看到「搜不到」，不知道其实角色存在。
      String? hint;
      if (records.isEmpty && withoutBirthday.isNotEmpty) {
        hint = '找到了「${withoutBirthday.first}」，'
            '但数据源里没有记录 TA 的生日，无法加入生日簿。\n'
            '你可以手动录入生日。';
      } else if (withoutBirthday.isNotEmpty) {
        hint = '另有 ${withoutBirthday.length} 个同名角色缺少生日信息，已略过。';
      }

      return RemoteSearchResult(
        records: records,
        source: RemoteSource.bangumi,
        notice: hint,
      );
    } catch (e) {
      return RemoteSearchResult(
        records: const [],
        source: RemoteSource.bangumi,
        error: 'Bangumi 请求失败：$e',
      );
    }
  }

  /// 取 Bangumi 角色详情。
  Future<Map<String, dynamic>?> _bgmDetail(
    HttpClient client,
    int id,
  ) async {
    try {
      final req = await client
          .getUrl(Uri.parse('$_bgmApi/v0/characters/$id'))
          .timeout(_timeout);
      req.headers
        ..set('User-Agent', 'sui-jian/1.0')
        ..set('Accept', 'application/json');

      final resp = await req.close().timeout(_timeout);
      if (resp.statusCode != 200) {
        await resp.drain<void>();
        return null;
      }
      final text = await resp.transform(utf8.decoder).join();
      return jsonDecode(text) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  // ────────────────────────────────────────────────────────────
  //  AniList
  // ────────────────────────────────────────────────────────────

  Future<RemoteSearchResult> _searchAniList(
    HttpClient client,
    String keyword,
    CharacterDataset? dataset,
  ) async {
    // 若本地数据集能把中文映射到罗马音，优先用罗马音查
    final query = _mapToRomaji(keyword, dataset) ?? keyword;

    try {
      const gql = r'''
        query ($search: String) {
          Page(page: 1, perPage: 12) {
            characters(search: $search, sort: SEARCH_MATCH) {
              id
              name { full native alternative }
              dateOfBirth { month day }
              image { large }
            }
          }
        }
      ''';

      final body = utf8.encode(jsonEncode({
        'query': gql,
        'variables': {'search': query},
      }));

      final req = await client
          .postUrl(Uri.parse('https://graphql.anilist.co'))
          .timeout(_timeout);
      req.headers
        ..set('Accept', 'application/json')
        ..set('User-Agent', 'sui-jian/1.0');
      req.headers.contentType =
          ContentType('application', 'json', charset: 'utf-8');
      req.contentLength = body.length;
      req.add(body);

      final resp = await req.close().timeout(_timeout);
      final text = await resp.transform(utf8.decoder).join();

      if (resp.statusCode == 429) {
        return const RemoteSearchResult(
          records: [],
          source: RemoteSource.anilist,
          error: 'AniList 请求过于频繁，请稍后再试',
        );
      }
      if (resp.statusCode != 200) {
        return RemoteSearchResult(
          records: const [],
          source: RemoteSource.anilist,
          error: 'AniList 返回 ${resp.statusCode}',
        );
      }

      final json = jsonDecode(text) as Map<String, dynamic>;
      final chars = json['data']?['Page']?['characters'] as List?;
      if (chars == null) {
        return const RemoteSearchResult(
          records: [],
          source: RemoteSource.anilist,
        );
      }

      final records = <CharacterRecord>[];
      for (final c in chars) {
        final dob = c['dateOfBirth'];
        if (dob == null) continue;
        final month = dob['month'] as int?;
        final day = dob['day'] as int?;
        if (month == null || day == null) continue;
        if (month < 1 || month > 12) continue;
        if (day < 1 || day > _daysInMonth(month)) continue;

        final names = c['name'];
        final full = names['full'] as String?;
        final native = names['native'] as String?;
        if (full == null && native == null) continue;

        // 相关性过滤：AniList 匹配失败时会返回热门角色，必须剔除。
        // 但若查询词本身是罗马音且结果名字包含它，就是有效结果。
        if (!_isRelevant(full ?? native!, keyword, query)) continue;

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

      return RemoteSearchResult(
        records: records,
        source: RemoteSource.anilist,
      );
    } catch (e) {
      return RemoteSearchResult(
        records: const [],
        source: RemoteSource.anilist,
        error: 'AniList 请求失败：$e',
      );
    }
  }

  // ────────────────────────────────────────────────────────────
  //  工具
  // ────────────────────────────────────────────────────────────

  /// 从本地数据集把中文/日文映射为罗马音。
  static String? _mapToRomaji(String keyword, CharacterDataset? dataset) {
    if (dataset == null) return null;
    final hits = dataset.search(keyword, limit: 3);
    for (final h in hits) {
      final r = h.nameOriginal;
      if (r != null && r.isNotEmpty && _isAscii(r)) return r;
    }
    return null;
  }

  /// 判断结果是否与关键词相关。
  static bool _isRelevant(String name, String keyword, String queryUsed) {
    final kw = keyword.toLowerCase().trim();
    final q = queryUsed.toLowerCase().trim();
    final n = name.toLowerCase();

    if (n.contains(kw) || kw.contains(n)) return true;
    if (q.isNotEmpty && (n.contains(q) || q.contains(n))) return true;

    return false;
  }

  /// 某月的天数（闰年按 29 天算，2/29 是合法生日）。
  static int _daysInMonth(int month) {
    const days = [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
    if (month < 1 || month > 12) return 0;
    return days[month - 1];
  }

  static bool _containsChinese(String s) =>
      RegExp(r'[\u4e00-\u9fa5]').hasMatch(s);

  static bool _isAscii(String s) => s.codeUnits.every((c) => c < 128);

  static String? _extractChineseName(Map<String, dynamic> detail) {
    final infobox = detail['infobox'] as List?;
    if (infobox == null) return null;
    for (final item in infobox) {
      final key = item['key'] as String? ?? '';
      if (key.contains('中文名')) {
        final v = item['value'];
        if (v is String && v.isNotEmpty) return v;
      }
    }
    return null;
  }
}

/// 兼容旧名。
typedef AniListSearchService = MultiSourceSearchService;
