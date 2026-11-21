/// 角色数据集抓取脚本。
///
/// **用途**：P2 阶段的一次性工具。在具备正常网络环境的机器上运行，
/// 抓取 Bangumi 与 AniList 的角色数据，生成
/// `assets/data/characters.json` 供应用内置使用。
///
/// **为什么需要预先生成**：
/// AniList 当前实际限流仅 30 次/分钟，若让 App 在运行时查 API，
/// 用户多点几下就会撞墙。预生成数据集可获得毫秒级离线搜索。
/// 详见 `docs/03-数据接口规格.md` §2.6。
///
/// 运行方式：
/// ```
/// dart run scripts/fetch_characters.dart --max-subjects 1500
/// ```
///
/// 产物：`assets/data/characters.json`
///
/// ⚠️ **本脚本目前是骨架**。三个源的请求与解析逻辑需在 P0 验证通过后，
/// 依据真实返回结构实现。
library;

import 'dart:convert';
import 'dart:io';

/// 命令行参数。
class _Options {
  _Options({
    required this.maxSubjects,
    required this.outputPath,
    required this.skipBangumi,
    required this.skipAniList,
  });

  final int maxSubjects;
  final String outputPath;
  final bool skipBangumi;
  final bool skipAniList;

  static _Options parse(List<String> args) {
    var maxSubjects = 1500;
    var output = 'assets/data/characters.json';
    var skipBgm = false;
    var skipAni = false;

    for (var i = 0; i < args.length; i++) {
      switch (args[i]) {
        case '--max-subjects':
          maxSubjects = int.parse(args[++i]);
        case '--output':
          output = args[++i];
        case '--skip-bangumi':
          skipBgm = true;
        case '--skip-anilist':
          skipAni = true;
        case '--help':
          _printUsage();
          exit(0);
      }
    }

    return _Options(
      maxSubjects: maxSubjects,
      outputPath: output,
      skipBangumi: skipBgm,
      skipAniList: skipAni,
    );
  }

  static void _printUsage() {
    stdout.writeln('''
用法: dart run scripts/fetch_characters.dart [选项]

选项:
  --max-subjects <n>   每个源最多抓取的条目数（默认 1500）
  --output <path>      输出路径（默认 assets/data/characters.json）
  --skip-bangumi       跳过 Bangumi
  --skip-anilist       跳过 AniList
  --help               显示此帮助
''');
  }
}

/// 数据集中的一条角色记录。
class _CharacterRecord {
  _CharacterRecord({
    required this.id,
    required this.name,
    required this.source,
    required this.sourceId,
    required this.month,
    required this.day,
    this.nameOriginal,
    this.aliases = const [],
    this.avatar,
  });

  final String id;
  final String name;
  final String source;
  final String sourceId;
  final int month;
  final int day;
  final String? nameOriginal;
  final List<String> aliases;
  final String? avatar;

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'nameOriginal': nameOriginal,
        'aliases': aliases,
        'month': month,
        'day': day,
        'avatar': avatar,
        'source': source,
        'sourceId': sourceId,
      };
}

Future<void> main(List<String> args) async {
  final opts = _Options.parse(args);

  stdout.writeln('=== 角色数据集抓取 ===');
  stdout.writeln('最多条目数: ${opts.maxSubjects}');
  stdout.writeln('输出: ${opts.outputPath}');
  stdout.writeln('');

  final records = <_CharacterRecord>[];

  if (!opts.skipBangumi) {
    stdout.writeln('[1/3] 抓取 Bangumi ...');
    final bgm = await _fetchBangumi(opts.maxSubjects);
    records.addAll(bgm);
    stdout.writeln('  获得 ${bgm.length} 条');
  }

  if (!opts.skipAniList) {
    stdout.writeln('[2/3] 抓取 AniList ...');
    final ani = await _fetchAniList(opts.maxSubjects);
    records.addAll(ani);
    stdout.writeln('  获得 ${ani.length} 条');
  }

  stdout.writeln('[3/3] 对齐去重 ...');
  final deduped = _deduplicate(records);
  stdout.writeln('  ${records.length} -> ${deduped.length} 条');

  _writeDataset(deduped, opts.outputPath);

  stdout.writeln('');
  stdout.writeln('完成，共 ${deduped.length} 条 -> ${opts.outputPath}');
}

// ─────────────────────────────────────────────────────────────
//  数据源实现（骨架）
// ─────────────────────────────────────────────────────────────

Future<List<_CharacterRecord>> _fetchBangumi(int maxSubjects) async {
  // TODO(P2): 实现步骤
  //   1. GET /v0/subjects?type=2&sort=rank&limit=50 分页取热门番剧
  //   2. 对每部番剧 GET /v0/subjects/{id}/characters 取角色列表
  //   3. 对每个角色 GET /v0/characters/{id} 取生日（列表接口不含生日）
  //   4. 从 infobox 中提取「简体中文名」作为显示名
  //   5. 限速：每个请求间隔 500ms，避免触发上游限制
  //
  // 关键约束：
  //   · 必须设置可识别的 User-Agent
  //   · 角色数量可能远超预期，需按 maxSubjects 截断
  //   · images 可能为 null，需容忍
  throw UnimplementedError(
    'Bangumi 抓取待 P2 阶段实现。'
    '请先运行 scripts/verify_apis.dart 确认实际返回结构。',
  );
}

Future<List<_CharacterRecord>> _fetchAniList(int maxSubjects) async {
  // TODO(P2): 实现步骤
  //   1. 用 GraphQL 分页查询热门 Media，带 characters 字段
  //   2. 强制传 isAdult: false
  //   3. 抽取 dateOfBirth 非空的角色
  //   4. 限速：AniList 当前实际限流 30 次/分钟，
  //      每请求间隔 2500ms，且需处理 429 + Retry-After
  //
  // 关键约束：
  //   · Page 的 page * perPage 不得超过 5000
  //   · CharacterSort 枚举中没有 BIRTHDAY，不要尝试按生日排序
  throw UnimplementedError(
    'AniList 抓取待 P2 阶段实现。'
    '请先运行 scripts/verify_apis.dart 确认实际返回结构。',
  );
}

// ─────────────────────────────────────────────────────────────
//  后处理
// ─────────────────────────────────────────────────────────────

/// 按「原名 + 别名」去重，冲突时保留先出现的（Bangumi 优先）。
List<_CharacterRecord> _deduplicate(List<_CharacterRecord> input) {
  final seen = <String, _CharacterRecord>{};

  for (final r in input) {
    // 过滤非法日期
    if (r.month < 1 || r.month > 12) continue;
    if (r.day < 1 || r.day > 31) continue;

    // 过滤不存在的日期（如 2/30、4/31）
    if (!_isValidDate(r.month, r.day)) continue;

    // 用「规范化名称」作为去重键
    final key = _normalizeName(r.nameOriginal ?? r.name);
    seen.putIfAbsent(key, () => r);
  }

  return seen.values.toList();
}

/// 判断「月-日」是否真实存在（按闰年判断，2/29 视为合法）。
bool _isValidDate(int month, int day) {
  const daysInMonth = [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
  if (month < 1 || month > 12) return false;
  return day >= 1 && day <= daysInMonth[month - 1];
}

/// 规范化名称用于去重：去空格、转小写、去常见后缀。
String _normalizeName(String name) {
  return name
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[\s\u3000]'), '')
      .replaceAll(RegExp(r'[（(].*?[）)]'), '');
}

void _writeDataset(List<_CharacterRecord> records, String path) {
  final output = {
    'meta': {
      'version': _versionTag(),
      'generatedAt': DateTime.now().toUtc().toIso8601String(),
      'count': records.length,
      'sources': ['bgm', 'anilist'],
    },
    'characters': records.map((r) => r.toJson()).toList(),
  };

  final file = File(path);
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(output),
  );
}

/// 生成形如 `2026.11` 的版本标签。
String _versionTag() {
  final now = DateTime.now();
  return '${now.year}.${now.month.toString().padLeft(2, '0')}';
}
