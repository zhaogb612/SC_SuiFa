/// 从 AniList 抓取角色数据，生成内置数据集。
///
/// **为什么用 AniList**：P0 实测确认它是当前网络下**唯一可达**的数据源
/// （Bangumi 与 Jikan 均被 DNS 污染 + SNI 阻断）。
/// 详见 `scripts/api-samples/P0-验证报告.md`。
///
/// **重要限制**：AniList 的 `search` 只匹配罗马音，不支持中日文。
/// 因此本脚本不做名称搜索，而是**按热门作品遍历角色**，
/// 再把日文名与罗马音都存下来，中文名由拼音检索补足。
///
/// 运行：
/// ```
/// dart run scripts/fetch_characters.dart
/// ```
///
/// 限流：实测 30 次/分钟。脚本按 2.2 秒/请求节流。
library;

import 'dart:convert';
import 'dart:io';

/// AniList GraphQL 端点。
const _endpoint = 'https://graphql.anilist.co';

/// 目标作品数（每部作品取其角色）。
const _defaultSubjectCount = 120;

/// 每部作品取的角色数。
const _charactersPerSubject = 12;

/// 请求间隔。AniList 实测限流 30 次/分钟 → 2 秒/次。
const _throttle = Duration(milliseconds: 2200);

Future<void> main(List<String> args) async {
  var subjectCount = _defaultSubjectCount;
  var output = 'assets/data/characters.json';

  for (var i = 0; i < args.length; i++) {
    switch (args[i]) {
      case '--subjects':
        subjectCount = int.parse(args[++i]);
      case '--output':
        output = args[++i];
      case '--help':
        stdout.writeln('用法: dart run scripts/fetch_characters.dart '
            '[--subjects N] [--output PATH]');
        return;
    }
  }

  stdout.writeln('=== AniList 角色数据抓取 ===');
  stdout.writeln('目标作品数: $subjectCount');
  stdout.writeln('输出: $output');
  stdout.writeln('');

  final client = HttpClient();
  client.connectionTimeout = const Duration(seconds: 30);

  try {
    // 1. 取热门作品
    stdout.writeln('[1/3] 获取热门作品 ...');
    final media = await _fetchPopularMedia(client, subjectCount);
    stdout.writeln('  获得 ${media.length} 部作品');

    // 2. 逐部取角色
    stdout.writeln('[2/3] 抓取角色 ...');
    final records = <_CharacterRecord>[];
    var idx = 0;
    for (final m in media) {
      idx++;
      stdout.write('\r  [$idx/${media.length}] ${m.title}');
      try {
        final chars = await _fetchCharacters(client, m.id);
        records.addAll(chars);
      } catch (e) {
        stdout.writeln('\n  ! 作品 ${m.id} 失败: $e');
      }
      await Future<void>.delayed(_throttle);
    }
    stdout.writeln('');
    stdout.writeln('  原始角色 ${records.length} 条');

    // 3. 去重 + 排序 + 写文件
    stdout.writeln('[3/3] 去重并写入 ...');
    final deduped = _dedupe(records);
    stdout.writeln('  去重后 ${deduped.length} 条');

    _writeDataset(deduped, output);
    stdout.writeln('');
    stdout.writeln('完成 → $output');
  } finally {
    client.close();
  }
}

// ─────────────────────────────────────────────────────────────
//  GraphQL
// ─────────────────────────────────────────────────────────────

Future<List<_Media>> _fetchPopularMedia(HttpClient client, int count) async {
  const query = r'''
    query ($page: Int, $perPage: Int) {
      Page(page: $page, perPage: $perPage) {
        media(sort: POPULARITY_DESC, type: ANIME, isAdult: false) {
          id
          title { native romaji }
        }
      }
    }
  ''';

  final result = <_Media>[];
  var page = 1;

  while (result.length < count) {
    final perPage = count - result.length;
    final capped = perPage > 50 ? 50 : perPage;

    final data = await _post(client, query, {
      'page': page,
      'perPage': capped,
    });

    final list = data['data']['Page']['media'] as List;
    if (list.isEmpty) break;

    for (final m in list) {
      final native = m['title']['native'] as String?;
      final romaji = m['title']['romaji'] as String?;
      result.add(
        _Media(
          id: m['id'] as int,
          title: native ?? romaji ?? '未知',
        ),
      );
    }

    if (list.length < capped) break;
    page++;
    await Future<void>.delayed(_throttle);
  }

  return result;
}

Future<List<_CharacterRecord>> _fetchCharacters(
  HttpClient client,
  int mediaId,
) async {
  const query = r'''
    query ($mediaId: Int, $perPage: Int) {
      Media(id: $mediaId) {
        characters(page: 1, perPage: $perPage, sort: [ROLE, RELEVANCE, ID]) {
          nodes {
            id
            name { full native alternative }
            dateOfBirth { month day }
            image { large }
            favourites
          }
        }
      }
    }
  ''';

  final data = await _post(client, query, {
    'mediaId': mediaId,
    'perPage': _charactersPerSubject,
  });

  final media = data['data']['Media'];
  if (media == null) return [];

  final nodes = media['characters']['nodes'] as List;
  final out = <_CharacterRecord>[];

  for (final n in nodes) {
    final dob = n['dateOfBirth'];
    if (dob == null) continue;

    final month = dob['month'] as int?;
    final day = dob['day'] as int?;
    if (month == null || day == null) continue;
    if (month < 1 || month > 12 || day < 1 || day > 31) continue;

    final names = n['name'];
    final full = names['full'] as String?;
    final native = names['native'] as String?;

    final image = n['image'];
    final avatar = image?['large'] as String?;

    out.add(
      _CharacterRecord(
        id: 'anilist:${n['id']}',
        sourceId: '${n['id']}',
        // full 是罗马音（AniList 的惯例），native 是日文原名
        nameRomaji: full ?? native ?? '未知',
        nameNative: native,
        month: month,
        day: day,
        avatar: avatar,
        favourites: (n['favourites'] as int?) ?? 0,
      ),
    );
  }

  return out;
}

Future<Map<String, dynamic>> _post(
  HttpClient client,
  String query,
  Map<String, dynamic> variables,
) async {
  final req = await client.postUrl(Uri.parse(_endpoint));
  req.headers
    ..set('Content-Type', 'application/json')
    ..set('Accept', 'application/json');
  req.write(jsonEncode({'query': query, 'variables': variables}));

  final resp = await req.close();

  // 处理限流：读 Retry-After 后重试一次
  if (resp.statusCode == 429) {
    final retry = resp.headers.value('retry-after');
    final wait = int.tryParse(retry ?? '') ?? 60;
    await resp.drain<void>();
    stdout.writeln('\n  限流，等待 ${wait}s ...');
    await Future<void>.delayed(Duration(seconds: wait));
    return _post(client, query, variables);
  }

  final body = await resp.transform(utf8.decoder).join();

  if (resp.statusCode != 200) {
    throw HttpException('HTTP ${resp.statusCode}: ${body.substring(0, 200)}');
  }

  final decoded = jsonDecode(body) as Map<String, dynamic>;
  if (decoded['errors'] != null) {
    throw Exception('GraphQL 错误: ${decoded['errors']}');
  }
  return decoded;
}

// ─────────────────────────────────────────────────────────────
//  数据模型
// ─────────────────────────────────────────────────────────────

class _Media {
  _Media({required this.id, required this.title});
  final int id;
  final String title;
}

class _CharacterRecord {
  _CharacterRecord({
    required this.id,
    required this.sourceId,
    required this.nameRomaji,
    required this.month,
    required this.day,
    this.nameNative,
    this.avatar,
    required this.favourites,
  });

  final String id;
  final String sourceId;
  final String nameRomaji;
  final String? nameNative;
  final int month;
  final int day;
  final String? avatar;
  final int favourites;
}

// ─────────────────────────────────────────────────────────────
//  后处理
// ─────────────────────────────────────────────────────────────

/// 按 AniList ID 去重，保留收藏数高的。
List<_CharacterRecord> _dedupe(List<_CharacterRecord> input) {
  final map = <String, _CharacterRecord>{};

  for (final r in input) {
    final existing = map[r.id];
    if (existing == null || r.favourites > existing.favourites) {
      map[r.id] = r;
    }
  }

  final list = map.values.toList()
    ..sort((a, b) => b.favourites.compareTo(a.favourites));

  return list;
}

void _writeDataset(List<_CharacterRecord> records, String path) {
  final now = DateTime.now();
  final version =
      '${now.year}.${now.month.toString().padLeft(2, '0')}';

  // 转成应用期望的格式。
  //
  // 注意 name 字段：应用把它当"显示名"。
  // 由于我们拿不到可靠的中文名，这里用罗马音作显示名，
  // 日文名放 nameNative 供日文用户检索。
  // 拼音字段留空——中文名缺失时无法生成，
  // 待将来接入中文数据源再补。
  final characters = records.map((r) {
    return {
      'id': r.id,
      'name': r.nameRomaji,
      'nameNative': r.nameNative,
      'nameOriginal': r.nameRomaji,
      'aliases': <String>[],
      'month': r.month,
      'day': r.day,
      'avatar': r.avatar,
      'source': 'anilist',
      'sourceId': r.sourceId,
    };
  }).toList();

  final output = {
    'meta': {
      'version': version,
      'generatedAt': now.toUtc().toIso8601String(),
      'count': characters.length,
      'sources': ['anilist'],
    },
    'characters': characters,
  };

  final file = File(path);
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(
    const JsonEncoder.withIndent(' ').convert(output),
  );

  final size = file.lengthSync();
  stdout.writeln('  文件大小: ${(size / 1024).toStringAsFixed(0)} KB');
}
