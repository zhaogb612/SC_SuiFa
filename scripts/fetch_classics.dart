/// 按名字定向抓取「经典角色」，补入数据集。
///
/// 为什么需要这个脚本：
/// 按热门作品抓取能覆盖当前流行番剧，但会漏掉年代久远的经典
/// （EVA、攻壳、星际牛仔等）——它们的作品热度已过峰值，
/// 不在 POPULARITY 前列。
///
/// 运行：
/// ```
/// dart run scripts/fetch_classics.dart
/// ```
///
/// 会读取现有的 characters.json，把清单里尚未收录的角色补进去。
library;

import 'dart:convert';
import 'dart:io';

import 'classic_characters.dart';

const _endpoint = 'https://graphql.anilist.co';
const _outPath = 'assets/data/characters.json';

/// 每个角色的查询间隔。
/// AniList 限流 30 次/分钟，清单约 100 条 → 至少 220 秒。
const _throttle = Duration(milliseconds: 2100);

Future<void> main(List<String> args) async {
  final limit = args.isNotEmpty ? int.parse(args[0]) : 999;

  final client = HttpClient();
  client.connectionTimeout = const Duration(seconds: 25);

  // 载入现有数据
  final existing = <String, Map<String, dynamic>>{};
  final names = <String>{};
  final f = File(_outPath);
  if (f.existsSync()) {
    final j = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
    for (final c in j['characters'] as List) {
      final m = c as Map<String, dynamic>;
      existing[m['id'] as String] = m;
      // 记录已有名称，避免重复抓取同一角色
      for (final k in ['name', 'nameNative', 'nameOriginal']) {
        final v = m[k];
        if (v is String && v.isNotEmpty) names.add(v.toLowerCase());
      }
    }
    stdout.writeln('现有 ${existing.length} 条');
  }

  final targets = kClassicCharacters.take(limit).toList();
  stdout.writeln('待补抓 ${targets.length} 个经典角色\n');

  var added = 0;
  var skipped = 0;
  var failed = 0;

  for (var i = 0; i < targets.length; i++) {
    final t = targets[i];
    stdout.write('\r[${i + 1}/${targets.length}] ${t.query}'.padRight(50));

    // 已收录则跳过
    if (names.contains(t.query.toLowerCase())) {
      skipped++;
      continue;
    }

    try {
      final rec = await _fetchOne(client, t.query);
      if (rec == null) {
        failed++;
      } else if (existing.containsKey(rec['id'])) {
        skipped++;
      } else {
        existing[rec['id'] as String] = rec;
        added++;
        // 名字加入集合防止重复
        for (final k in ['name', 'nameNative', 'nameOriginal']) {
          final v = rec[k];
          if (v is String && v.isNotEmpty) names.add(v.toLowerCase());
        }
      }
    } catch (e) {
      failed++;
      stdout.writeln('\n  ! ${t.query} 失败: $e');
    }

    // 每 10 条写一次盘
    if ((i + 1) % 10 == 0) {
      _save(existing);
    }

    await Future<void>.delayed(_throttle);
  }

  _save(existing);

  stdout.writeln('\n');
  stdout.writeln('新增 $added，跳过 $skipped，失败 $failed');
  stdout.writeln('总计 ${existing.length} 条 → $_outPath');

  client.close();
}

Future<Map<String, dynamic>?> _fetchOne(
  HttpClient client,
  String query,
) async {
  const q = r'''
    query ($search: String) {
      Page(page: 1, perPage: 3) {
        characters(search: $search, sort: SEARCH_MATCH) {
          id
          name { full native }
          dateOfBirth { month day }
          image { large }
        }
      }
    }
  ''';

  final d = await _gql(client, q, {'search': query});
  final chars = d['data']?['Page']?['characters'] as List?;
  if (chars == null || chars.isEmpty) return null;

  // 取第一个有生日的
  for (final c in chars) {
    final dob = c['dateOfBirth'];
    if (dob == null) continue;
    final mo = dob['month'] as int?;
    final dy = dob['day'] as int?;
    if (mo == null || dy == null || mo < 1 || mo > 12 || dy < 1 || dy > 31) {
      continue;
    }

    final nm = c['name'];
    final full = nm['full'] as String?;
    final native = nm['native'] as String?;
    if (full == null && native == null) continue;

    return {
      'id': 'anilist:${c['id']}',
      'name': full ?? native,
      'nameNative': native,
      'nameOriginal': full,
      'aliases': <String>[],
      'month': mo,
      'day': dy,
      'avatar': c['image']?['large'],
      'source': 'anilist',
      'sourceId': '${c['id']}',
    };
  }

  return null;
}

Future<Map<String, dynamic>> _gql(
  HttpClient client,
  String q,
  Map<String, dynamic> vars,
) async {
  final req = await client.postUrl(Uri.parse(_endpoint));
  req.headers.set('Content-Type', 'application/json');
  req.write(jsonEncode({'query': q, 'variables': vars}));
  final resp = await req.close();

  if (resp.statusCode == 429) {
    await resp.drain<void>();
    stdout.writeln('\n  限流，等 60s ...');
    await Future<void>.delayed(const Duration(seconds: 60));
    return _gql(client, q, vars);
  }

  final body = await resp.transform(utf8.decoder).join();
  if (resp.statusCode != 200) {
    throw HttpException('HTTP ${resp.statusCode}');
  }
  final d = jsonDecode(body) as Map<String, dynamic>;
  if (d['errors'] != null) throw Exception('${d['errors']}');
  return d;
}

void _save(Map<String, Map<String, dynamic>> data) {
  final list = data.values.toList()
    ..sort((a, b) {
      final ma = a['month'] as int;
      final mb = b['month'] as int;
      if (ma != mb) return ma.compareTo(mb);
      return (a['day'] as int).compareTo(b['day'] as int);
    });

  final out = {
    'meta': {
      'version': '2026.11',
      'generatedAt': DateTime.now().toUtc().toIso8601String(),
      'count': list.length,
      'sources': ['anilist'],
    },
    'characters': list,
  };

  File(_outPath).writeAsStringSync(
    const JsonEncoder.withIndent(' ').convert(out),
  );
}
