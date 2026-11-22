import 'dart:convert';
import 'dart:io';

const endpoint = 'https://graphql.anilist.co';
const outPath = 'assets/data/characters.json';

Future<void> main() async {
  // 这些是确认在 AniList 上有生日的角色
  final targets = ['Conan Edogawa', 'Hatsune Miku', 'Miku Hatsune',
                   'Ran Mouri', 'Shinichi Kudo', 'Kogoro Mouri',
                   'Doraemon', 'Nobita Nobi', 'Naruto Uzumaki'];

  final client = HttpClient();
  client.connectionTimeout = const Duration(seconds: 25);

  final existing = <String, Map<String, dynamic>>{};
  final names = <String>{};
  final f = File(outPath);
  final j = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
  for (final c in j['characters'] as List) {
    final m = c as Map<String, dynamic>;
    existing[m['id'] as String] = m;
    for (final k in ['name', 'nameNative', 'nameOriginal']) {
      final v = m[k];
      if (v is String && v.isNotEmpty) names.add(v.toLowerCase());
    }
  }
  print('现有 ${existing.length} 条');

  var added = 0;
  for (final t in targets) {
    if (names.contains(t.toLowerCase())) {
      print('  跳过（已收录）: $t');
      continue;
    }
    try {
      final rec = await _fetch(client, t);
      if (rec == null) {
        print('  未找到有效生日: $t');
      } else if (existing.containsKey(rec['id'])) {
        print('  跳过（ID 已存在）: $t');
      } else {
        existing[rec['id'] as String] = rec;
        names.add((rec['name'] as String).toLowerCase());
        added++;
        print('  ✓ $t → ${rec['name']} ${rec['month']}/${rec['day']}');
      }
    } catch (e) {
      print('  失败: $t ($e)');
    }
    await Future<void>.delayed(const Duration(milliseconds: 2200));
  }

  _save(existing);
  print('\n新增 $added，总计 ${existing.length} 条');
  client.close();
}

Future<Map<String, dynamic>?> _fetch(HttpClient client, String q) async {
  const query = r'''
    query ($search: String) {
      Page(page: 1, perPage: 3) {
        characters(search: $search, sort: SEARCH_MATCH) {
          id name { full native } dateOfBirth { month day } image { large }
        }
      }
    }
  ''';
  final req = await client.postUrl(Uri.parse(endpoint));
  req.headers.set('Content-Type', 'application/json');
  req.write(jsonEncode({'query': query, 'variables': {'search': q}}));
  final resp = await req.close();
  if (resp.statusCode == 429) {
    await resp.drain<void>();
    await Future<void>.delayed(const Duration(seconds: 60));
    return _fetch(client, q);
  }
  final body = await resp.transform(utf8.decoder).join();
  final d = jsonDecode(body) as Map<String, dynamic>;
  final list = d['data']?['Page']?['characters'] as List?;
  if (list == null) return null;

  for (final c in list) {
    final dob = c['dateOfBirth'];
    if (dob == null) continue;
    final mo = dob['month'] as int?, dy = dob['day'] as int?;
    if (mo == null || dy == null) continue;
    final nm = c['name'];
    return {
      'id': 'anilist:${c['id']}',
      'name': nm['full'] ?? nm['native'],
      'nameNative': nm['native'],
      'nameOriginal': nm['full'],
      'aliases': <String>[],
      'month': mo, 'day': dy,
      'avatar': c['image']?['large'],
      'source': 'anilist',
      'sourceId': '${c['id']}',
    };
  }
  return null;
}

void _save(Map<String, Map<String, dynamic>> data) {
  final list = data.values.toList()
    ..sort((a, b) {
      final ma = a['month'] as int, mb = b['month'] as int;
      if (ma != mb) return ma.compareTo(mb);
      return (a['day'] as int).compareTo(b['day'] as int);
    });
  File(outPath).writeAsStringSync(const JsonEncoder.withIndent(' ').convert({
    'meta': {
      'version': '2026.11',
      'generatedAt': DateTime.now().toUtc().toIso8601String(),
      'count': list.length,
      'sources': ['anilist'],
    },
    'characters': list,
  }));
}
