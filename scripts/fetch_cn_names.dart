/// 从 Bangumi 反代抓取角色数据，补齐中文名。
///
/// ═══════════════════════════════════════════════════════════════
///  背景
/// ═══════════════════════════════════════════════════════════════
///
/// 现有数据集来自 AniList，**只有罗马音与日文名，没有中文名**。
/// 导致中文搜索几乎不可用。
///
/// 探查发现 `bgmapi.anibt.net`（Bangumi 个人自建反代）可用，
/// 能拿到「简体中文名」。详见 `scripts/api-samples/Bangumi反代探查报告.md`。
///
/// ═══════════════════════════════════════════════════════════════
///  策略
/// ═══════════════════════════════════════════════════════════════
///
/// 1. 读取现有 characters.json（AniList 数据）
/// 2. 用日文名反查 Bangumi 角色，取中文名
/// 3. 由中文名生成拼音
/// 4. 合并写回
///
/// **只做补充，不重建**——避免丢失已有数据，也降低抓取量。
///
/// ═══════════════════════════════════════════════════════════════
///  注意
/// ═══════════════════════════════════════════════════════════════
///
/// · 反代是个人服务，可能随时失效，只用于构建期
/// · 节流 500ms/请求，避免给对方造成压力
/// · 同名角色很多，必须靠日文名精确匹配
library;

import 'dart:convert';
import 'dart:io';

/// Bangumi 反代地址。
const _bgmApi = 'https://bgmapi.anibt.net';

/// 请求节流。
const _throttle = Duration(milliseconds: 500);

/// 数据集路径。
const _datasetPath = 'assets/data/characters.json';

Future<void> main(List<String> args) async {
  var limit = 99999;
  var onlyMissing = true;

  for (var i = 0; i < args.length; i++) {
    switch (args[i]) {
      case '--limit':
        limit = int.parse(args[++i]);
      case '--all':
        onlyMissing = false;
      case '--help':
        stdout.writeln('用法: dart run scripts/fetch_cn_names.dart '
            '[--limit N] [--all]');
        return;
    }
  }

  final client = HttpClient();
  client.connectionTimeout = const Duration(seconds: 20);

  // 载入现有数据集
  final file = File(_datasetPath);
  if (!file.existsSync()) {
    stderr.writeln('数据集不存在: $_datasetPath');
    exit(1);
  }

  final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  final characters = (json['characters'] as List).cast<Map<String, dynamic>>();

  stdout.writeln('现有 ${characters.length} 条');
  stdout.writeln('模式: ${onlyMissing ? "仅补充缺中文名的" : "全部重新查询"}');
  stdout.writeln('');

  var updated = 0;
  var skipped = 0;
  var failed = 0;
  var processed = 0;

  for (var i = 0; i < characters.length; i++) {
    // 注意：limit 限制的是「已处理数」而非「已更新数」。
    // 早期版本误用 updated 判断，导致找不到中文名时
    // updated 恒为 0，循环会跑完全部记录。
    if (processed >= limit) break;

    final c = characters[i];
    final currentName = c['name'] as String? ?? '';

    // 判断是否已有中文名
    final hasChinese = _containsChinese(currentName);
    if (onlyMissing && hasChinese) {
      skipped++;
      continue;
    }

    processed++;
    stdout.write('\r[$processed] 查询 ${currentName.padRight(30)}');

    try {
      final info = await _lookupByName(
        client,
        c['nameNative'] as String? ?? currentName,
        expectMonth: c['month'] as int? ?? 0,
        expectDay: c['day'] as int? ?? 0,
      );

      if (info == null) {
        failed++;
        await Future<void>.delayed(_throttle);
        continue;
      }

      // 写入中文字段
      if (info['nameCn'] != null && (info['nameCn'] as String).isNotEmpty) {
        c['name'] = info['nameCn'];
        c['nameCn'] = info['nameCn'];
        updated++;
      }

      // 若 AniList 缺生日而 Bangumi 有，也补上
      if (c['month'] == null && info['month'] != null) {
        c['month'] = info['month'];
        c['day'] = info['day'];
      }

      // 记录 Bangumi ID 便于溯源
      c['bgmId'] = info['id'];
    } catch (e) {
      failed++;
    }

    await Future<void>.delayed(_throttle);

    // 每 20 条落盘一次
    if (processed % 20 == 0) {
      _save(json, characters);
      stdout.write('  ✓ 已保存');
    }
  }

  _save(json, characters);

  stdout.writeln('');
  stdout.writeln('');
  stdout.writeln('补充 $updated 条，已有中文名跳过 $skipped 条，失败 $failed 条');

  client.close();
}

// ─────────────────────────────────────────────────────────────
//  查询
// ─────────────────────────────────────────────────────────────

/// 按名称 + 生日查询 Bangumi 角色。
///
/// ═══════════════════════════════════════════════════════════════
///  为什么必须校验生日
/// ═══════════════════════════════════════════════════════════════
///
/// 早期版本只按名字匹配，没有完全同名时直接取第一个结果，
/// 导致大量错误：
///   物間寧人 → 取到「物部大树」
///   芥川銀   → 取到「芥川一诗」
///   南空ナオミ → 取到「南」
///
/// 这些都是**同名但不同角色**。加生日校验后，
/// 只有名字与生日都对上才接受，错误率大幅下降。
///
/// [expectMonth] / [expectDay] 来自 AniList 数据，是可信的。
Future<Map<String, dynamic>?> _lookupByName(
  HttpClient client,
  String name, {
  required int expectMonth,
  required int expectDay,
}) async {
  // 1. 搜索角色
  final searchResult = await _post(
    client,
    '/v0/search/characters',
    {'keyword': name},
  );

  final list = searchResult?['data'] as List?;
  if (list == null || list.isEmpty) return null;

  // 2. 找出所有名字完全匹配的候选
  final candidates = <int>[];
  for (final item in list) {
    final n = item['name'] as String? ?? '';
    if (n == name) {
      final id = item['id'] as int?;
      if (id != null) candidates.add(id);
    }
  }

  // 没有完全同名 → 放弃。宁可不补中文名，也不填错。
  if (candidates.isEmpty) return null;

  // 3. 逐个取详情，校验生日
  for (final id in candidates.take(3)) {
    final detail = await _get(client, '/v0/characters/$id');
    if (detail == null) continue;

    final month = detail['birth_mon'] as int?;
    final day = detail['birth_day'] as int?;

    // 生日必须与 AniList 一致，否则视为不同角色
    if (month != expectMonth || day != expectDay) {
      continue;
    }

    // 4. 提取中文名
    final nameCn = _extractChineseName(detail);
    if (nameCn == null || nameCn.isEmpty) continue;

    return {
      'id': id,
      'nameCn': nameCn,
      'month': month,
      'day': day,
    };
  }

  return null;
}

/// 从 infobox 提取「简体中文名」。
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

Future<Map<String, dynamic>?> _get(HttpClient client, String path) async {
  try {
    final req = await client.getUrl(Uri.parse('$_bgmApi$path'));
    req.headers
      ..set('User-Agent', 'sui-jian/0.14.0 (dataset builder)')
      ..set('Accept', 'application/json');

    final resp = await req.close();
    if (resp.statusCode != 200) {
      await resp.drain<void>();
      return null;
    }

    final body = await resp.transform(utf8.decoder).join();
    return jsonDecode(body) as Map<String, dynamic>;
  } catch (e) {
    stderr.writeln('\n  [GET ] 失败: ');
    return null;
  }
}

Future<Map<String, dynamic>?> _post(
  HttpClient client,
  String path,
  Map<String, dynamic> body,
) async {
  try {
    final req = await client.postUrl(Uri.parse('$_bgmApi$path'));
    req.headers
      ..set('User-Agent', 'sui-jian/0.14.0 (dataset builder)')
      ..set('Accept', 'application/json');
    req.headers.contentType = ContentType('application', 'json', charset: 'utf-8');

    // ⚠️ 关键：必须用 add(utf8.encode(...)) 而不是 write(...)。
    // HttpClientRequest.write() 默认按 Latin-1 编码，
    // 遇到中文/日文会抛 "Contains invalid characters"。
    // 这个异常曾被 try/catch 静默吞掉，导致所有查询都"失败"
    // 但没有任何错误输出——极难排查。
    final bytes = utf8.encode(jsonEncode(body));
    req.contentLength = bytes.length;
    req.add(bytes);

    final resp = await req.close();
    if (resp.statusCode != 200) {
      await resp.drain<void>();
      return null;
    }

    final text = await resp.transform(utf8.decoder).join();
    return jsonDecode(text) as Map<String, dynamic>;
  } catch (e) {
    // 不要静默吞掉异常——之前正是因为吞了异常，
    // 编码错误导致的所有查询失败都没有任何输出，
    // 排查花了很久。
    stderr.writeln('\n  [POST ] 失败: ');
    return null;
  }
}

// ─────────────────────────────────────────────────────────────
//  工具
// ─────────────────────────────────────────────────────────────

/// 判断字符串是否含中文字符。
bool _containsChinese(String s) {
  return RegExp(r'[\u4e00-\u9fa5]').hasMatch(s);
}

void _save(Map<String, dynamic> meta, List<Map<String, dynamic>> chars) {
  meta['characters'] = chars;
  (meta['meta'] as Map<String, dynamic>)['count'] = chars.length;
  (meta['meta'] as Map<String, dynamic>)['generatedAt'] =
      DateTime.now().toUtc().toIso8601String();

  File(_datasetPath).writeAsStringSync(
    const JsonEncoder.withIndent(' ').convert(meta),
  );
}
