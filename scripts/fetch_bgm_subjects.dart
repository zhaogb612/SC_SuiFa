/// 从 Bangumi 反代「反向」抓取：先取热门作品，再取其角色。
///
/// ═══════════════════════════════════════════════════════════════
///  为什么换策略
/// ═══════════════════════════════════════════════════════════════
///
/// 之前是「拿 AniList 的日文名去 Bangumi 搜」，问题：
///   · 每次搜索要额外取详情校验生日，2-3 次请求/角色
///   · 日文名在 Bangumi 上未必唯一，仍需生日校验
///   · 669 条要跑 40+ 分钟
///
/// 现在改为**正向抓取**：从 Bangumi 的作品出发，
///   作品 → 角色列表（一次请求拿到全列表）
///         → 逐个取详情（拿中文名 + 生日）
///
/// 这样每条角色的成本降到 1 次请求，且中文名 100% 来自 Bangumi，
/// 不存在「从别处借名字」的错配。
///
/// ═══════════════════════════════════════════════════════════════
///  输出
/// ═══════════════════════════════════════════════════════════════
///
/// 新增一个 `characters_bgm.json`，与现有 `characters.json` 合并时
/// 按「日文名」对齐，Bangumi 侧提供中文名。
library;

import 'dart:convert';
import 'dart:io';

const _api = 'https://bgmapi.anibt.net';
const _throttle = Duration(milliseconds: 550);
const _outputPath = 'assets/data/characters.json';

Future<void> main(List<String> args) async {
  final maxSubjects = args.isNotEmpty ? int.parse(args[0]) : 60;

  final client = HttpClient();
  client.connectionTimeout = const Duration(seconds: 20);

  // 载入现有数据集
  final file = File(_outputPath);
  final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  final characters = (json['characters'] as List).cast<Map<String, dynamic>>();

  // 建立「日文名 → 记录」索引，便于后续对齐
  final byNative = <String, Map<String, dynamic>>{};
  for (final c in characters) {
    final n = c['nameNative'] as String?;
    if (n != null && n.isNotEmpty) byNative[n] = c;
  }

  stdout.writeln('现有 ${characters.length} 条，其中 ${byNative.length} 条有日文名');
  stdout.writeln('目标：抓取 $maxSubjects 部作品的角色，补充中文名');
  stdout.writeln('');

  // 1. 取热门作品
  stdout.writeln('[1/3] 取热门作品 ...');
  final subjects = await _fetchPopularSubjects(client, maxSubjects);
  stdout.writeln('  获得 ${subjects.length} 部');

  // 2. 遍历作品取角色
  stdout.writeln('[2/3] 抓取角色 ...');
  var matched = 0;
  var newAdds = 0;
  var idx = 0;

  for (final subj in subjects) {
    idx++;
    stdout.write('\r  [$idx/${subjects.length}] ${subj.name}'.padRight(60));

    final chars = await _fetchSubjectCharacters(client, subj.id);
    if (chars == null) {
      await Future<void>.delayed(_throttle);
      continue;
    }

    for (final c in chars.take(20)) {
      final id = c['id'] as int?;
      final native = c['name'] as String?;
      if (id == null || native == null) continue;

      // 已在数据集中 → 取详情补中文名
      if (byNative.containsKey(native)) {
        final existing = byNative[native]!;
        if (existing['nameCn'] != null) continue;

        final detail = await _fetchDetail(client, id);
        await Future<void>.delayed(_throttle);
        if (detail == null) continue;

        final cn = _extractChineseName(detail);
        if (cn != null && cn.isNotEmpty) {
          existing['name'] = cn;
          existing['nameCn'] = cn;
          existing['bgmId'] = id;
          matched++;
        }
        continue;
      }

      // 不在数据集中 → 新增
      final detail = await _fetchDetail(client, id);
      await Future<void>.delayed(_throttle);
      if (detail == null) continue;

      final month = detail['birth_mon'] as int?;
      final day = detail['birth_day'] as int?;
      if (month == null || day == null) continue;
      if (month < 1 || month > 12 || day < 1 || day > 31) continue;

      final cn = _extractChineseName(detail);
      final images = detail['images'];
      final avatar = images is Map ? images['large'] as String? : null;

      characters.add({
        'id': 'bgm:$id',
        'name': cn ?? native,
        'nameCn': cn,
        'nameNative': native,
        'nameOriginal': null,
        'aliases': <String>[],
        'month': month,
        'day': day,
        'avatar': avatar,
        'source': 'bgm',
        'sourceId': '$id',
      });
      byNative[native] = characters.last;
      newAdds++;
    }

    if (idx % 5 == 0) _save(json, characters);
  }

  _save(json, characters);

  stdout.writeln('');
  stdout.writeln('');
  stdout.writeln('补充中文名 $matched 条，新增角色 $newAdds 条');
  stdout.writeln('总计 ${characters.length} 条，'
      '有中文名 ${characters.where((c) => c['nameCn'] != null).length} 条');

  client.close(force: true);
}

// ─────────────────────────────────────────────────────────────
//  API
// ─────────────────────────────────────────────────────────────

class _Subject {
  _Subject(this.id, this.name);
  final int id;
  final String name;
}

Future<List<_Subject>> _fetchPopularSubjects(
  HttpClient client,
  int count,
) async {
  final out = <_Subject>[];
  var offset = 0;

  // Bangumi 没有「按收藏数排序」的公开搜索，
  // 用 type=2（动画）+ sort=heat 近似
  while (out.length < count) {
    final body = utf8.encode(jsonEncode({
      'keyword': '',
      'sort': 'heat',
      'filter': {'type': [2]},
    }));

    try {
      final req = await client.postUrl(
        Uri.parse('$_api/v0/search/subjects?limit=20&offset=$offset'),
      );
      req.headers
        ..set('User-Agent', 'sui-jian/1.0 (dataset builder)')
        ..set('Accept', 'application/json');
      req.headers.contentType =
          ContentType('application', 'json', charset: 'utf-8');
      req.contentLength = body.length;
      req.add(body);

      final resp = await req.close();
      if (resp.statusCode != 200) {
        await resp.drain<void>();
        break;
      }
      final text = await resp.transform(utf8.decoder).join();
      final j = jsonDecode(text) as Map<String, dynamic>;
      final list = j['data'] as List?;
      if (list == null || list.isEmpty) break;

      for (final s in list) {
        final id = s['id'] as int?;
        final name = s['name'] as String?;
        if (id != null && name != null) out.add(_Subject(id, name));
      }
      offset += list.length;
      if (list.length < 20) break;
      await Future<void>.delayed(_throttle);
    } catch (e) {
      stderr.writeln('\n  作品列表失败: $e');
      break;
    }
  }

  return out.take(count).toList();
}

Future<List<Map<String, dynamic>>?> _fetchSubjectCharacters(
  HttpClient client,
  int subjectId,
) async {
  try {
    final req = await client
        .getUrl(Uri.parse('$_api/v0/subjects/$subjectId/characters'))
        .timeout(const Duration(seconds: 15));
    req.headers
      ..set('User-Agent', 'sui-jian/1.0')
      ..set('Accept', 'application/json');

    final resp = await req.close();
    if (resp.statusCode != 200) {
      await resp.drain<void>();
      return null;
    }
    final text = await resp.transform(utf8.decoder).join();
    final list = jsonDecode(text) as List;
    return list.cast<Map<String, dynamic>>();
  } catch (_) {
    return null;
  }
}

Future<Map<String, dynamic>?> _fetchDetail(
  HttpClient client,
  int characterId,
) async {
  try {
    final req = await client
        .getUrl(Uri.parse('$_api/v0/characters/$characterId'))
        .timeout(const Duration(seconds: 15));
    req.headers
      ..set('User-Agent', 'sui-jian/1.0')
      ..set('Accept', 'application/json');

    final resp = await req.close();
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

String? _extractChineseName(Map<String, dynamic> detail) {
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

void _save(Map<String, dynamic> meta, List<Map<String, dynamic>> chars) {
  meta['characters'] = chars;
  final m = meta['meta'] as Map<String, dynamic>;
  m['count'] = chars.length;
  m['generatedAt'] = DateTime.now().toUtc().toIso8601String();
  m['nameCnCount'] = chars.where((c) => c['nameCn'] != null).length;

  File(_outputPath).writeAsStringSync(
    const JsonEncoder.withIndent(' ').convert(meta),
  );
}
