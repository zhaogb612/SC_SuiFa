import 'dart:async';
import 'dart:convert';
import 'dart:io';

const endpoint = 'https://graphql.anilist.co';
const outPath = 'assets/data/characters.json';

Future<void> main(List<String> args) async {
  final targetPages = args.isNotEmpty ? int.parse(args[0]) : 4;
  final client = HttpClient();
  client.connectionTimeout = const Duration(seconds: 25);

  // 载入已有数据
  final existing = <String, Map<String, dynamic>>{};
  final f = File(outPath);
  if (f.existsSync()) {
    try {
      final j = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
      for (final c in j['characters'] as List) {
        existing[c['id'] as String] = c as Map<String, dynamic>;
      }
      stdout.writeln('已有 ${existing.length} 条');
    } catch (_) {}
  }

  for (var page = 1; page <= targetPages; page++) {
    stdout.writeln('[page $page/$targetPages] 取作品 ...');
    final mediaList = await _gql(client, r'''
      query ($page: Int) {
        Page(page: $page, perPage: 20) {
          media(sort: POPULARITY_DESC, type: ANIME, isAdult: false) {
            id title { native }
          }
        }
      }
    ''', {'page': page});

    final media = (mediaList['data']['Page']['media'] as List);
    stdout.writeln('  ${media.length} 部作品');

    for (final m in media) {
      final id = m['id'] as int;
      try {
        final d = await _gql(client, r'''
          query ($id: Int) {
            Media(id: $id) {
              characters(page: 1, perPage: 25, sort: [ROLE, RELEVANCE, ID]) {
                nodes {
                  id name { full native }
                  dateOfBirth { month day }
                  image { large }
                  favourites
                }
              }
            }
          }
        ''', {'id': id});

        final nodes = d['data']['Media']?['characters']?['nodes'] as List?;
        if (nodes == null) continue;

        var added = 0;
        for (final n in nodes) {
          final dob = n['dateOfBirth'];
          if (dob == null) continue;
          final mo = dob['month'] as int?;
          final dy = dob['day'] as int?;
          if (mo == null || dy == null || mo < 1 || mo > 12 || dy < 1 || dy > 31) continue;

          final cid = 'anilist:${n['id']}';
          if (existing.containsKey(cid)) continue;

          final nm = n['name'];
          final full = nm['full'] as String?;
          final native = nm['native'] as String?;
          if (full == null && native == null) continue;

          existing[cid] = {
            'id': cid,
            'name': full ?? native,
            'nameNative': native,
            'nameOriginal': full,
            'aliases': <String>[],
            'month': mo,
            'day': dy,
            'avatar': n['image']?['large'],
            'source': 'anilist',
            'sourceId': '${n['id']}',
          };
          added++;
        }
        stdout.write('\r  累计 ${existing.length} 条 (+$added)   ');
        await Future<void>.delayed(const Duration(milliseconds: 2100));
      } catch (e) {
        stdout.writeln('\n  ! media $id 失败: $e');
        await Future<void>.delayed(const Duration(seconds: 5));
      }
    }

    // 每页写一次盘，中断也不丢
    _save(existing);
    stdout.writeln('\n  ✓ 已写入 ${existing.length} 条');
  }

  client.close();
  stdout.writeln('\n完成：${existing.length} 条 → $outPath');
}

Future<Map<String, dynamic>> _gql(
    HttpClient client, String q, Map<String, dynamic> vars) async {
  final req = await client.postUrl(Uri.parse(endpoint));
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
  if (resp.statusCode != 200) throw HttpException('HTTP ${resp.statusCode}');
  final d = jsonDecode(body) as Map<String, dynamic>;
  if (d['errors'] != null) throw Exception('${d['errors']}');
  return d;
}

void _save(Map<String, Map<String, dynamic>> data) {
  final list = data.values.toList()
    ..sort((a, b) {
      final ma = a['month'] as int, mb = b['month'] as int;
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
  File(outPath).writeAsStringSync(
      const JsonEncoder.withIndent(' ').convert(out));
}
