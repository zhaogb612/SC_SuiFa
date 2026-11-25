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

import 'package:flutter/foundation.dart';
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
    this.needsDetail = false,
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

  /// 这批结果是否还没取详情（生日未加载）。
  final bool needsDetail;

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

  /// 取单个角色的完整信息（生日、中文名、头像）。
  ///
  /// 返回 null 表示该角色没有生日数据，无法加入生日簿。
  /// 这是「按需加载」的入口：用户点击某条结果时才调用。
  Future<CharacterRecord?> loadDetail(String sourceId);

  /// 后台渐进补齐一批结果的详情（生日、头像）。
  ///
  /// ═══════════════════════════════════════════════════════
  ///  为什么需要
  /// ═══════════════════════════════════════════════════════
  ///
  /// 用户反馈：「搜出来的角色很多没有生日、没有头像」。
  ///
  /// 根因：搜索为了速度（10 秒 → 1.4 秒），结果里
  /// month/day 全是 0 占位，头像也是 null。
  /// 详情要等用户点某一条才加载。
  ///
  /// 但用户看到列表时并不知道哪些「待加载」，
  /// 只觉得「这应用搜出来的东西是空的」。
  ///
  /// 这个方法是折中：
  /// · 列表先秒出（不阻塞）
  /// · 后台逐个补齐，每补一个就回调一次
  /// · UI 上那些「生日待加载」会逐个变成真实日期
  ///
  /// [onItemReady] 每补成一条就调用一次，
  /// 让 UI 能渐进更新而不是等全部完成。
  /// [maxItems] 限制补齐数量——补 20 条要 20 次请求，
  /// 太多会拖垮反代。
  Stream<CharacterRecord> enrichWithDetails(
    List<CharacterRecord> records, {
    int maxItems = 12,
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
        ..set('User-Agent', 'sui-jian/1.0 (https://github.com/zhaogb612/SC_SuiFa)')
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

      // ═══════════════════════════════════════════════════════
      //  列表立即返回，详情后台补
      // ═══════════════════════════════════════════════════════
      //
      // 之前的问题：
      //   · `take(3)` 硬限制，搜「椎名」只出 3 条，实际有更多
      //   · 每个详情串行请求（~600ms），取 3 个就要 2 秒
      //   · 并发反而更慢（反代被打满，实测 17 秒）
      //
      // 现在的做法：
      //   1. **先用搜索结果里的名字立即返回**（1 次请求，~1.4 秒）
      //      此时 month/day 为 0，UI 显示「生日加载中」
      //   2. 详情由调用方按需调用 [loadDetail]，或用
      //      [enrichWithDetails] 后台渐进补齐
      //
      // 这样结果数量不再受限，速度也回到单次请求的水平。
      final records = <CharacterRecord>[];

      for (final item in list) {
        final id = item['id'] as int?;
        final name = item['name'] as String?;
        if (id == null || name == null || name.isEmpty) continue;

        records.add(
          CharacterRecord(
            id: 'bgm:$id',
            source: 'bgm',
            sourceId: '$id',
            name: name,
            nameNative: name,
            nameOriginal: null,
            // month/day 为 0 表示「尚未加载」。
            // 加入生日簿前必须先取详情，UI 会拦住。
            month: 0,
            day: 0,
            avatar: null,
          ),
        );
      }

      return RemoteSearchResult(
        records: records,
        source: RemoteSource.bangumi,
        // 标记这批结果还没取详情
        needsDetail: true,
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
  //  详情（按需加载）
  // ────────────────────────────────────────────────────────────

  /// 缓存已取过的详情，避免重复请求。
  ///
  /// 搜索一次、点开几条、退回来再点，都不该重新拉。
  static final Map<String, CharacterRecord?> _detailCache = {};

  @override
  @override
  Stream<CharacterRecord> enrichWithDetails(
    List<CharacterRecord> records, {
    int maxItems = 12,
  }) async* {
    // 只补前 maxItems 条：补太多请求会拖垮反代，
    // 而且用户通常只看前几屏
    final targets = records
        .where((r) => r.month == 0 || r.avatar == null)
        .take(maxItems);

    for (final record in targets) {
      try {
        final detail = await loadDetail(record.id);
        if (detail == null) {
          // 这个角色在数据源里确实没有生日，
          // 无法补齐——跳过，UI 保持「无生日数据」
          continue;
        }

        // 用原名做兜底：搜索结果的 name 往往更准
        yield CharacterRecord(
          id: detail.id,
          source: detail.source,
          sourceId: detail.sourceId,
          name: record.name.isNotEmpty ? record.name : detail.name,
          nameNative: detail.nameNative,
          nameOriginal: detail.nameOriginal,
          month: detail.month,
          day: detail.day,
          avatar: detail.avatar,
          nameCn: detail.nameCn,
        );
      } catch (e) {
        debugPrint('补齐详情失败 ${record.id}: $e');
      }
    }
  }
  Future<CharacterRecord?> loadDetail(String sourceId) async {
    // sourceId 形如 "bgm:7043" 或 "anilist:12345"
    final cached = _detailCache[sourceId];
    if (cached != null) return cached;

    final parts = sourceId.split(':');
    if (parts.length != 2) return null;

    final source = parts[0];
    final id = int.tryParse(parts[1]);
    if (id == null) return null;

    final client = _client ?? HttpClient();
    client.connectionTimeout = _timeout;

    try {
      if (source == 'bgm') {
        final record = await _bgmFullRecord(client, id);
        _detailCache[sourceId] = record;
        return record;
      }
      if (source == 'anilist') {
        final record = await _anilistFullRecord(client, id);
        _detailCache[sourceId] = record;
        return record;
      }
      return null;
    } finally {
      if (_client == null) client.close(force: true);
    }
  }

  /// 取 Bangumi 角色的完整信息。
  Future<CharacterRecord?> _bgmFullRecord(
    HttpClient client,
    int id,
  ) async {
    final detail = await _bgmDetail(client, id);
    if (detail == null) return null;

    final month = detail['birth_mon'] as int?;
    final day = detail['birth_day'] as int?;

    final validDate = month != null &&
        day != null &&
        month >= 1 &&
        month <= 12 &&
        day >= 1 &&
        day <= _daysInMonth(month);

    final nameNative = detail['name'] as String? ?? '';
    final nameCn = _extractChineseName(detail);
    final images = detail['images'];
    final avatar = images is Map ? images['large'] as String? : null;

    // ═══════════════════════════════════════════════════════
    //  即使没有生日，也要返回记录（带头像）
    // ═══════════════════════════════════════════════════════
    //
    // 用户反馈：「搜灰原哀，返回灰色头像、生日 0-0」。
    //
    // 旧实现这里直接 `return null`，把**头像也一起丢了**。
    // 结果用户看到一个灰头像的空壳，还以为是应用坏了。
    //
    // 现在改为：没有生日时 month/day 保持 0，
    // 但名字和头像照常返回。
    // UI 会根据 month == 0 显示「数据源未记录生日」，
    // 同时正常显示头像——用户至少知道「找到了这个人」。
    return CharacterRecord(
      id: 'bgm:$id',
      source: 'bgm',
      sourceId: '$id',
      name: nameCn ?? nameNative,
      nameCn: nameCn,
      nameNative: nameNative,
      nameOriginal: null,
      month: validDate ? month : 0,
      day: validDate ? day : 0,
      avatar: avatar,
    );
  }

  /// 取 AniList 角色的完整信息。
  Future<CharacterRecord?> _anilistFullRecord(
    HttpClient client,
    int id,
  ) async {
    try {
      const gql = r'''
        query ($id: Int) {
          Character(id: $id) {
            id
            name { full native alternative }
            dateOfBirth { month day }
            image { large }
          }
        }
      ''';

      final body = utf8.encode(jsonEncode({
        'query': gql,
        'variables': {'id': id},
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
      if (resp.statusCode != 200) {
        await resp.drain<void>();
        return null;
      }

      final text = await resp.transform(utf8.decoder).join();
      final json = jsonDecode(text) as Map<String, dynamic>;
      final c = json['data']?['Character'] as Map<String, dynamic>?;
      if (c == null) return null;

      final dob = c['dateOfBirth'];
      if (dob == null) return null;
      final month = dob['month'] as int?;
      final day = dob['day'] as int?;
      if (month == null || day == null) return null;
      if (month < 1 || month > 12) return null;
      if (day < 1 || day > _daysInMonth(month)) return null;

      final names = c['name'];
      final full = names['full'] as String?;
      final native = names['native'] as String?;

      return CharacterRecord(
        id: 'anilist:$id',
        source: 'anilist',
        sourceId: '$id',
        name: full ?? native ?? '',
        nameNative: native,
        nameOriginal: full,
        month: month,
        day: day,
        avatar: c['image']?['large'] as String?,
      );
    } catch (_) {
      return null;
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
