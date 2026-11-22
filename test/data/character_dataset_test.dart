/// [CharacterDataset] 的单元测试。
///
/// 重点覆盖：
/// - 脏数据的容错（单条坏数据不应拖垮整个数据集）
/// - 名称规范化
/// - 搜索的多级匹配策略
/// - **拼音检索**（P0 实测后新增，用于解决中文检索问题）
/// - 边界：空关键字、无结果、超限
library;

import 'dart:convert';

import 'package:birthday_book/data/services/character_dataset.dart';
import 'package:flutter_test/flutter_test.dart';

/// 构造一份测试用的数据集 JSON。
String buildDatasetJson() {
  return jsonEncode({
    'meta': {
      'version': '2026.11',
      'generatedAt': '2026-11-22T00:00:00Z',
      'count': 5,
      'sources': ['bgm', 'anilist'],
    },
    'characters': [
      {
        'id': 'bgm:1',
        'name': '雷姆',
        'nameNative': 'レム',
        'nameOriginal': 'Rem',
        'aliases': ['蕾姆'],
        'pinyin': 'leimu',
        'pinyinInitials': 'lm',
        'month': 2,
        'day': 2,
        'avatar': 'https://example.com/rem.jpg',
        'source': 'bgm',
        'sourceId': '1',
      },
      {
        'id': 'bgm:2',
        'name': '拉姆',
        'nameNative': 'ラム',
        'nameOriginal': 'Ram',
        'aliases': [],
        'pinyin': 'lamu',
        'pinyinInitials': 'lm',
        'month': 2,
        'day': 5,
        'source': 'bgm',
        'sourceId': '2',
      },
      {
        'id': 'bgm:3',
        'name': '初音未来',
        'nameNative': '初音ミク',
        'nameOriginal': 'Hatsune Miku',
        'aliases': ['Miku'],
        'pinyin': 'chuyinweilai',
        'pinyinInitials': 'cywl',
        'month': 8,
        'day': 31,
        'source': 'anilist',
        'sourceId': '3',
      },
      {
        'id': 'bgm:4',
        'name': '雷',
        'nameNative': 'イカズチ',
        'nameOriginal': 'Rai',
        'aliases': [],
        'pinyin': 'lei',
        'pinyinInitials': 'l',
        'month': 12,
        'day': 25,
        'source': 'bgm',
        'sourceId': '4',
      },
      {
        'id': 'bgm:5',
        'name': '斯派克',
        'nameNative': 'スパイク・スピーゲル',
        'nameOriginal': 'Spike Spiegel',
        'aliases': [],
        'pinyin': 'sipaike',
        'pinyinInitials': 'spk',
        'month': 6,
        'day': 26,
        'source': 'anilist',
        'sourceId': '5',
      },
    ],
  });
}

void main() {
  group('CharacterDataset.parse', () {
    test('正常解析全部条目', () {
      final ds = CharacterDataset.parse(buildDatasetJson());
      expect(ds.length, 5);
      expect(ds.meta.version, '2026.11');
      expect(ds.meta.sources, ['bgm', 'anilist']);
      expect(ds.meta.generatedAt, isNotNull);
    });

    test('解析拼音字段', () {
      final ds = CharacterDataset.parse(buildDatasetJson());
      final rem = ds.findById('bgm:1');
      expect(rem!.pinyin, 'leimu');
      expect(rem.pinyinInitials, 'lm');
    });

    test('拼音字段缺失时为 null（向后兼容旧数据集）', () {
      final json = jsonEncode({
        'meta': {'version': 'x', 'count': 1},
        'characters': [
          {
            'id': 'a:1', 'name': 'A', 'month': 1, 'day': 1,
            'source': 'bgm', 'sourceId': '1',
          },
        ],
      });
      final ds = CharacterDataset.parse(json);
      expect(ds.records.first.pinyin, isNull);
      expect(ds.records.first.pinyinInitials, isNull);
    });

    test('跳过缺字段的条目', () {
      final json = jsonEncode({
        'meta': {'version': 'x', 'count': 4},
        'characters': [
          // 完整
          {'id': 'ok:1', 'name': 'A', 'month': 1, 'day': 1,
            'source': 'bgm', 'sourceId': '1'},
          // 缺 name → 跳过
          {'id': 'bad:1', 'month': 1, 'day': 1,
            'source': 'bgm', 'sourceId': '2'},
          // 缺 source / sourceId，但 id 可拆分 → 现在能通过
          {'id': 'ok:2', 'name': 'C', 'month': 1, 'day': 1},
          // 缺 id → 跳过
          {'name': 'D', 'month': 1, 'day': 1,
            'source': 'bgm', 'sourceId': '4'},
        ],
      });
      final ds = CharacterDataset.parse(json);

      // 第 1、3 条有效（source/sourceId 可从 id 推导）
      expect(ds.length, 2);

      // 验证推导结果正确
      final derived = ds.search('C');
      expect(derived, isNotEmpty);
      expect(derived.first.id, 'ok:2');
    });

    test('id 格式非法时跳过', () {
      final json = jsonEncode({
        'meta': {'version': 'x', 'count': 2},
        'characters': [
          // id 没有冒号，无法拆分 source
          {'id': 'nosep', 'name': 'A', 'month': 1, 'day': 1},
          // id 冒号在末尾，sourceId 为空
          {'id': 'x:', 'name': 'B', 'month': 1, 'day': 1},
        ],
      });
      final ds = CharacterDataset.parse(json);
      expect(ds.length, 0, reason: '无法推导 source 的条目应被跳过');
    });

    test('跳过非法日期', () {
      final json = jsonEncode({
        'meta': {'version': 'x', 'count': 5},
        'characters': [
          {'id': 'a:1', 'name': 'A', 'month': 13, 'day': 1,
            'source': 'bgm', 'sourceId': '1'},
          {'id': 'a:2', 'name': 'B', 'month': 0, 'day': 1,
            'source': 'bgm', 'sourceId': '2'},
          {'id': 'a:3', 'name': 'C', 'month': 4, 'day': 31,
            'source': 'bgm', 'sourceId': '3'},
          {'id': 'a:4', 'name': 'D', 'month': 2, 'day': 29,
            'source': 'bgm', 'sourceId': '4'},
          {'id': 'a:5', 'name': 'E', 'month': 2, 'day': 30,
            'source': 'bgm', 'sourceId': '5'},
        ],
      });
      final ds = CharacterDataset.parse(json);
      expect(ds.length, 1);
      expect(ds.records.first.id, 'a:4', reason: '2/29 应被视为合法日期');
    });

    test('非法 JSON 抛 DatasetFormatException', () {
      expect(
        () => CharacterDataset.parse('not json'),
        throwsA(isA<DatasetFormatException>()),
      );
    });

    test('缺少 characters 数组时抛异常', () {
      expect(
        () => CharacterDataset.parse(jsonEncode({'meta': {}})),
        throwsA(isA<DatasetFormatException>()),
      );
    });
  });

  group('normalizeName', () {
    test('去除空白并转小写', () {
      expect(CharacterDataset.normalizeName('  Rem  '), 'rem');
      expect(CharacterDataset.normalizeName('初音 未来'), '初音未来');
      expect(CharacterDataset.normalizeName('初音\u3000未来'), '初音未来');
    });

    test('去除括号补充', () {
      expect(CharacterDataset.normalizeName('雷姆（Re:Zero）'), '雷姆');
      expect(CharacterDataset.normalizeName('Rem (Re:Zero)'), 'rem');
    });

    test('去除间隔符', () {
      expect(
        CharacterDataset.normalizeName('スパイク・スピーゲル'),
        'スパイクスピーゲル',
      );
      expect(
        CharacterDataset.normalizeName('Spike Spiegel'),
        'spikespiegel',
      );
    });
  });

  group('search 基础匹配', () {
    late CharacterDataset ds;

    setUp(() {
      ds = CharacterDataset.parse(buildDatasetJson());
    });

    test('中文精确匹配', () {
      final results = ds.search('雷姆');
      expect(results, isNotEmpty);
      expect(results.first.name, '雷姆');
    });

    test('日文原名匹配', () {
      final results = ds.search('レム');
      expect(results, isNotEmpty);
      expect(results.first.id, 'bgm:1');
    });

    test('英文名匹配（大小写不敏感）', () {
      expect(ds.search('rem').first.id, 'bgm:1');
      expect(ds.search('REM').first.id, 'bgm:1');
    });

    test('别名匹配', () {
      final results = ds.search('蕾姆');
      expect(results, isNotEmpty);
      expect(results.first.id, 'bgm:1');
    });

    test('前缀匹配', () {
      final results = ds.search('初音');
      expect(results.any((r) => r.name == '初音未来'), isTrue);
    });

    test('空关键字返回空列表', () {
      expect(ds.search(''), isEmpty);
      expect(ds.search('   '), isEmpty);
    });

    test('无匹配返回空列表', () {
      expect(ds.search('完全不存在的角色名xyz'), isEmpty);
    });

    test('limit 生效', () {
      expect(ds.search('姆', limit: 1).length, 1);
    });

    test('结果按 id 去重', () {
      final ids = ds.search('雷姆').map((r) => r.id).toList();
      expect(ids.length, ids.toSet().length);
    });
  });

  group('search 拼音检索（P0 实测后新增）', () {
    late CharacterDataset ds;

    setUp(() {
      ds = CharacterDataset.parse(buildDatasetJson());
    });

    test('拼音全拼可命中', () {
      final results = ds.search('leimu');
      expect(results, isNotEmpty, reason: '输入 leimu 应命中雷姆');
      expect(results.first.id, 'bgm:1');
    });

    test('拼音首字母可命中', () {
      final results = ds.search('cywl');
      expect(results, isNotEmpty, reason: '输入 cywl 应命中初音未来');
      expect(results.first.name, '初音未来');
    });

    test('拼音大小写不敏感', () {
      expect(ds.search('LEIMU').first.id, 'bgm:1');
      expect(ds.search('LeiMu').first.id, 'bgm:1');
    });

    test('拼音前缀匹配', () {
      // 注意：当关键字与某条记录的拼音「完全相等」时，
      // 会走精确命中分支并直接返回该条，不再做前缀扫描。
      // 这是刻意的优先级设计：精确匹配优先于模糊匹配。
      //
      // 因此这里用 "leim"（不是任何记录的完整拼音）来测前缀行为，
      // 它应命中 "leimu"（雷姆）。
      final results = ds.search('leim');
      expect(results, isNotEmpty, reason: '输入 leim 应前缀命中雷姆');
      expect(results.first.id, 'bgm:1');
    });

    test('拼音完全相等时精确优先', () {
      // "lei" 与「雷」的拼音完全相等 → 只返回「雷」
      final results = ds.search('lei');
      expect(results.first.id, 'bgm:4', reason: '精确匹配应优先');
    });

    test('首字母相同会返回多个结果', () {
      // 雷姆与拉姆的拼音首字母都是 lm
      final results = ds.search('lm');
      final ids = results.map((r) => r.id).toSet();
      expect(ids.contains('bgm:1'), isTrue);
      expect(ids.contains('bgm:2'), isTrue);
    });

    test('中文与拼音都能命中同一角色', () {
      final byChinese = ds.search('雷姆').first.id;
      final byPinyin = ds.search('leimu').first.id;
      final byInitials = ds.search('lm').map((r) => r.id);
      expect(byChinese, byPinyin);
      expect(byInitials.contains(byChinese), isTrue);
    });

    test('日文与罗马音都能命中', () {
      final byJp = ds.search('レム').first.id;
      final byRomaji = ds.search('Rem').first.id;
      expect(byJp, byRomaji);
    });

    test('间隔符不影响罗马音匹配', () {
      final withSpace = ds.search('Spike Spiegel');
      final withoutSpace = ds.search('spikespiegel');
      expect(withSpace, isNotEmpty);
      expect(withoutSpace, isNotEmpty);
      expect(withSpace.first.id, withoutSpace.first.id);
    });
  });

  group('findById', () {
    test('能找到', () {
      final ds = CharacterDataset.parse(buildDatasetJson());
      expect(ds.findById('bgm:1')?.name, '雷姆');
    });

    test('找不到返回 null', () {
      final ds = CharacterDataset.parse(buildDatasetJson());
      expect(ds.findById('nope:999'), isNull);
    });
  });

  group('empty', () {
    test('空数据集', () {
      final ds = CharacterDataset.empty;
      expect(ds.isEmpty, isTrue);
      expect(ds.length, 0);
      expect(ds.search('任意'), isEmpty);
    });
  });
}
