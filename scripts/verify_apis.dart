/// API 连通性验证脚本。
///
/// **用途**：P0 阶段的验证工具。在具备正常网络环境的机器上运行，
/// 实测 Bangumi / AniList / Jikan 三个数据源的真实返回结构。
///
/// **为什么需要这个脚本**：
/// 项目搭建环境的出站网络受限，无法直连三个 API，
/// 因此 `docs/03-数据接口规格.md` 中的部分结论来自官方文档阅读
/// 而非实际调用。本脚本用于补齐这一验证缺口。
///
/// 运行方式：
/// ```
/// dart run scripts/verify_apis.dart
/// ```
///
/// 输出：在 `scripts/api-samples/` 下生成样本 JSON 与一份验证报告。
library;

import 'dart:convert';
import 'dart:io';

/// 待验证的角色名。选择的是中日文常见角色，覆盖不同数据源的命中情况。
const _probeKeywords = <String>[
  'レム', // 雷姆 — 日文原名
  '雷姆', // 雷姆 — 中文名
  'Rem', // 雷姆 — 罗马音
  '初音ミク', // 初音未来
  'Hatsune Miku',
];

/// 验证结果条目。
class ProbeResult {
  ProbeResult({
    required this.source,
    required this.keyword,
    required this.ok,
    this.note = '',
    this.elapsedMs = 0,
    this.payload,
  });

  final String source;
  final String keyword;
  final bool ok;
  final String note;
  final int elapsedMs;
  final Object? payload;
}

Future<void> main(List<String> args) async {
  stdout.writeln('=== 角色数据源连通性验证 ===');
  stdout.writeln('时间: ${DateTime.now().toIso8601String()}');
  stdout.writeln('');

  final outDir = Directory('scripts/api-samples');
  if (!outDir.existsSync()) {
    outDir.createSync(recursive: true);
  }

  final results = <ProbeResult>[];

  results.addAll(await _probeBangumi());
  results.addAll(await _probeAniList());
  results.addAll(await _probeJikan());

  _writeSamples(outDir, results);
  _writeReport(outDir, results);

  final failures = results.where((r) => !r.ok).length;
  stdout.writeln('');
  stdout.writeln('完成: ${results.length} 项，失败 $failures 项');
  stdout.writeln('样本已写入: ${outDir.path}');

  exitCode = failures > 0 ? 1 : 0;
}

// ─────────────────────────────────────────────────────────────
//  Bangumi
// ─────────────────────────────────────────────────────────────

Future<List<ProbeResult>> _probeBangumi() async {
  stdout.writeln('[1/3] Bangumi ...');
  final results = <ProbeResult>[];
  final client = HttpClient();

  for (final kw in _probeKeywords.take(3)) {
    final sw = Stopwatch()..start();
    try {
      // 角色搜索是 POST
      final uri = Uri.parse('https://api.bgm.tv/v0/search/characters');
      final req = await client.postUrl(uri);
      req.headers
        ..set('Content-Type', 'application/json')
        // Bangumi 要求可识别的 User-Agent，否则可能被拒绝或限流
        ..set(
          'User-Agent',
          'birthday-book-verify/0.1.0 '
              '(https://github.com/your-name/birthday-book)',
        );
      req.write(jsonEncode({'keyword': kw}));

      final resp = await req.close();
      final body = await resp.transform(utf8.decoder).join();
      sw.stop();

      final ok = resp.statusCode == 200;
      results.add(
        ProbeResult(
          source: 'bangumi',
          keyword: kw,
          ok: ok,
          elapsedMs: sw.elapsedMilliseconds,
          note: ok ? '' : 'HTTP ${resp.statusCode}',
          payload: ok ? jsonDecode(body) : body,
        ),
      );
      stdout.writeln('  $kw -> ${resp.statusCode} (${sw.elapsedMilliseconds}ms)');
    } catch (e) {
      sw.stop();
      results.add(
        ProbeResult(
          source: 'bangumi',
          keyword: kw,
          ok: false,
          elapsedMs: sw.elapsedMilliseconds,
          note: e.toString(),
        ),
      );
      stdout.writeln('  $kw -> 失败: $e');
    }

    // 温和限速
    await Future<void>.delayed(const Duration(milliseconds: 600));
  }

  client.close();
  return results;
}

// ─────────────────────────────────────────────────────────────
//  AniList
// ─────────────────────────────────────────────────────────────

Future<List<ProbeResult>> _probeAniList() async {
  stdout.writeln('[2/3] AniList ...');
  final results = <ProbeResult>[];
  final client = HttpClient();

  const query = r'''
    query ($search: String) {
      Page(page: 1, perPage: 5) {
        characters(search: $search, sort: SEARCH_MATCH) {
          id
          name { full native alternative }
          dateOfBirth { year month day }
          image { large medium }
          siteUrl
        }
      }
    }
  ''';

  for (final kw in _probeKeywords.take(3)) {
    final sw = Stopwatch()..start();
    try {
      final uri = Uri.parse('https://graphql.anilist.co');
      final req = await client.postUrl(uri);
      req.headers.set('Content-Type', 'application/json');
      req.headers.set('Accept', 'application/json');
      req.write(jsonEncode({
        'query': query,
        'variables': {'search': kw},
      }));

      final resp = await req.close();
      final body = await resp.transform(utf8.decoder).join();
      sw.stop();

      // 记录限流响应头，这是本次验证的重点之一
      final remaining = resp.headers.value('x-ratelimit-remaining');
      final limit = resp.headers.value('x-ratelimit-limit');

      final ok = resp.statusCode == 200;
      results.add(
        ProbeResult(
          source: 'anilist',
          keyword: kw,
          ok: ok,
          elapsedMs: sw.elapsedMilliseconds,
          note: ok
              ? 'rateLimit=$limit, remaining=$remaining'
              : 'HTTP ${resp.statusCode}',
          payload: ok ? jsonDecode(body) : body,
        ),
      );
      stdout.writeln(
        '  $kw -> ${resp.statusCode} '
        '(限流 $limit / 剩余 $remaining, ${sw.elapsedMilliseconds}ms)',
      );
    } catch (e) {
      sw.stop();
      results.add(
        ProbeResult(
          source: 'anilist',
          keyword: kw,
          ok: false,
          elapsedMs: sw.elapsedMilliseconds,
          note: e.toString(),
        ),
      );
      stdout.writeln('  $kw -> 失败: $e');
    }

    // AniList 当前实际限流 30 次/分钟，保守限速
    await Future<void>.delayed(const Duration(milliseconds: 2500));
  }

  client.close();
  return results;
}

// ─────────────────────────────────────────────────────────────
//  Jikan
// ─────────────────────────────────────────────────────────────

Future<List<ProbeResult>> _probeJikan() async {
  stdout.writeln('[3/3] Jikan ...');
  final results = <ProbeResult>[];
  final client = HttpClient();

  // 已知角色 ID，直接取详情最稳，能确定 birthday 字段格式
  const knownIds = [40, 1, 2];

  for (final id in knownIds) {
    final sw = Stopwatch()..start();
    try {
      final uri = Uri.parse('https://api.jikan.moe/v4/characters/$id');
      final req = await client.getUrl(uri);
      req.headers.set('Accept', 'application/json');

      final resp = await req.close();
      final body = await resp.transform(utf8.decoder).join();
      sw.stop();

      final ok = resp.statusCode == 200;
      Object? parsed;
      if (ok) {
        parsed = jsonDecode(body);
        // 重点提取 birthday 字段，这是本次验证的核心目标
        if (parsed is Map && parsed['data'] is Map) {
          final data = parsed['data'] as Map;
          stdout.writeln(
            '  id=$id -> ${data['name']} '
            '| birthday=${data['birthday']} '
            '(${sw.elapsedMilliseconds}ms)',
          );
        }
      } else {
        stdout.writeln('  id=$id -> HTTP ${resp.statusCode}');
      }

      results.add(
        ProbeResult(
          source: 'jikan',
          keyword: '#$id',
          ok: ok,
          elapsedMs: sw.elapsedMilliseconds,
          note: ok ? '' : 'HTTP ${resp.statusCode}',
          payload: parsed ?? body,
        ),
      );
    } catch (e) {
      sw.stop();
      results.add(
        ProbeResult(
          source: 'jikan',
          keyword: '#$id',
          ok: false,
          elapsedMs: sw.elapsedMilliseconds,
          note: e.toString(),
        ),
      );
      stdout.writeln('  id=$id -> 失败: $e');
    }

    // Jikan 限流较严，保守限速
    await Future<void>.delayed(const Duration(milliseconds: 1500));
  }

  client.close();
  return results;
}

// ─────────────────────────────────────────────────────────────
//  输出
// ─────────────────────────────────────────────────────────────

void _writeSamples(Directory outDir, List<ProbeResult> results) {
  for (final r in results) {
    if (r.payload == null) continue;
    final safeKw = r.keyword.replaceAll(RegExp(r'[^a-zA-Z0-9\u4e00-\u9fa5]'), '_');
    final file = File('${outDir.path}/${r.source}_$safeKw.json');
    try {
      file.writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(r.payload),
      );
    } catch (_) {
      // 非 JSON 内容（如错误响应）按文本写入
      file.writeAsStringSync(r.payload.toString());
    }
  }
}

void _writeReport(Directory outDir, List<ProbeResult> results) {
  final buf = StringBuffer()
    ..writeln('# API 连通性验证报告')
    ..writeln()
    ..writeln('> 由 `scripts/verify_apis.dart` 自动生成')
    ..writeln()
    ..writeln('生成时间：${DateTime.now().toIso8601String()}')
    ..writeln()
    ..writeln('## 结果汇总')
    ..writeln()
    ..writeln('| 数据源 | 查询 | 状态 | 耗时 | 备注 |')
    ..writeln('|---|---|---|---|---|');

  for (final r in results) {
    buf.writeln(
      '| ${r.source} | `${r.keyword}` | '
      '${r.ok ? '✅' : '❌'} | ${r.elapsedMs}ms | ${r.note} |',
    );
  }

  buf
    ..writeln()
    ..writeln('## 待确认事项')
    ..writeln()
    ..writeln('运行完成后请人工核对以下项目，并回填到 '
        '`docs/03-数据接口规格.md`：')
    ..writeln()
    ..writeln('1. **Jikan 的 `birthday` 字段实际格式** —— ')
    ..writeln('   是否为 `"May 5"`？是否存在 null、含年份、')
    ..writeln('   范围值（如 `"May 5-12"`）等边界情况？')
    ..writeln('2. **AniList 实际限流阈值** —— ')
    ..writeln('   响应头中的 `x-ratelimit-limit` 是否为 30？')
    ..writeln('3. **Bangumi 对 User-Agent 的要求** —— ')
    ..writeln('   使用上述 UA 是否正常返回？')
    ..writeln('4. **各源中文名覆盖度** —— ')
    ..writeln('   Bangumi 返回的中文名比例如何？')
    ..writeln('5. **无生日角色的比例** —— ')
    ..writeln('   搜索结果中有多少条 `hasBirthday == false`？');

  File('${outDir.path}/REPORT.md').writeAsStringSync(buf.toString());
}
