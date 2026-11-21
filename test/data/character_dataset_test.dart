/// [CharacterDataset] 的单元测试。
///
/// 重点覆盖：
/// - 脏数据的容错（单条坏数据不应拖垮整个数据集）
/// - 名称规范化
/// - 搜索的三级匹配策略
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
      'generatedAt': '2026-11-21T00:00:00Z',
      'count': 5,
      'sources': ['bgm', 'anilist'],
    },
    'characters': [
      {
        'id': 'bgm:1',
        'name': '雷姆',
        'nameOriginal': 'レム',
        'aliases': ['Rem', '蕾姆'],
        'month': 2,
        'day': 2,
        'avatar': 'https://example.com/rem.jpg',
        'source': 'bgm',
        'sourceId': '1',
      },
      {
        'id': 'bgm:2',
        'name': '拉姆',
        'nameOriginal': 'ラム',
        'aliases': ['Ram'],
        'month': 2,
        'day': 5,
        'source': 'bgm',
        'sourceId': '2',
      },
      {
        'id': 'anilist:3',
        'name': '初音未来',
        'nameOriginal': '初音ミク',
        'aliases': ['Hatsune Miku', 'Miku'],
        'month': 8,
        'day': 31,
        'source': 'anilist',
        'sourceId': '3',
      },
      {
        'id': 'bgm:4',
        'name': '雷',
        'month': 12,
        'day': 25,
        'source': 'bgm',
        'sourceId': '4',
      },
      {
        'id': 'bgm:5',
        'name': '雷姆（Re:Zero）',
        'month': 2,
        'day': 2,
        'source': 'bgm',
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

    test('跳过缺字段的条目', () {
      final json = jsonEncode({
        'meta': {'version': 'x', 'count': 4},
        'characters': [
          {'id': 'ok:1', 'name': 'A', 'month': 1, 'day': 1,
            'source': 'bgm', 'sourceId': '1'},
          {'id': 'bad:1', 'month': 1, 'day': 1,
            'source': 'bgm', 'sourceId': '2'}, // 缺 name
          {'id': 'bad:2', 'name': 'C', 'month': 1, 'day': 1,
            'source': 'bgm'}, // 缺 sourceId
          {'name': 'D', 'month': 1, 'day': 1,
            'source': 'bgm', 'sourceId': '4'}, // 缺 id
        ],
      });
      final ds = CharacterDataset.parse(json);
      expect(ds.length, 1, reason: '只有第 1 条是完整的');
    });

    test('跳过非法日期', () {
      final json = jsonEncode({
        'meta': {'version': 'x', 'count': 5},
        'characters': [
          {'id': 'a:1', 'name': 'A', 'month': 13, 'day': 1,
            'source': 'bgm', 'sourceId': '1'}, // 13 月
          {'id': 'a:2', 'name': 'B', 'month': 0, 'day': 1,
            'source': 'bgm', 'sourceId': '2'}, // 0 月
          {'id': 'a:3', 'name': 'C', 'month': 4, 'day': 31,
            'source': 'bgm', 'sourceId': '3'}, // 4 月无 31 日
          {'id': 'a:4', 'name': 'D', 'month': 2, 'day': 29,
            'source': 'bgm', 'sourceId': '4'}, // 2/29 合法（闰年）
          {'id': 'a:5', 'name': 'E', 'month': 2, 'day': 30,
            'source': 'bgm', 'sourceId': '5'}, // 2/30 非法
        ],
      });
      final ds = CharacterDataset.parse(json);
      expect(ds.length, 1);
      expect(ds.records.first.id, 'a:4', reason: '2/29 应被视为合法日期');
    });

    test('别名为非字符串时被忽略', () {
      final json = jsonEncode({
        'meta': {'version': 'x', 'count': 1},
        'characters': [
          {
            'id': 'a:1', 'name': 'A', 'month': 1, 'day': 1,
            'source': 'bgm', 'sourceId': '1',
            'aliases': ['ok', 123, null, '  ', 'fine'],
          },
        ],
      });
      final ds = CharacterDataset.parse(json);
      expect(ds.records.first.aliases, ['ok', 'fine']);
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
      expect(
        CharacterDataset.normalizeName('雷姆（Re:Zero）'),
        '雷姆',
      );
      expect(CharacterDataset.normalizeName('Rem (Re:Zero)'), 'rem');
    });
  });

  group('search', () {
    late CharacterDataset ds;

    setUp(() {
      ds = CharacterDataset.parse(buildDatasetJson());
    });

    test('中文精确匹配', () {
      final results = ds.search('雷姆');
      expect(results, isNotEmpty);
      expect(results.first.name, '雷姆');
    });

    test('日文原名精确匹配', () {
      final results = ds.search('レム');
      expect(results, isNotEmpty);
      expect(results.first.id, 'bgm:1');
    });

    test('英文别名匹配（大小写不敏感）', () {
      final results = ds.search('rem');
      expect(results, isNotEmpty);
      expect(results.first.id, 'bgm:1');

      final upper = ds.search('REM');
      expect(upper, isNotEmpty);
      expect(upper.first.id, 'bgm:1');
    });

    test('前缀匹配：搜「初音」命中「初音未来」', () {
      final results = ds.search('初音');
      expect(results, isNotEmpty);
      expect(results.any((r) => r.name == '初音未来'), isTrue);
    });

    test('子串匹配：搜「姆」命中带姆的角色', () {
      final results = ds.search('姆');
      expect(results.length, greaterThanOrEqualTo(2));
      final ids = results.map((r) => r.id).toSet();
      expect(ids.contains('bgm:1'), isTrue);
      expect(ids.contains('bgm:2'), isTrue);
    });

    test('括号补充不影响匹配', () {
      final results = ds.search('雷姆（Re:Zero）');
      expect(results, isNotEmpty);
      expect(results.first.name, '雷姆');
    });

    test('空关键字返回空列表', () {
      expect(ds.search(''), isEmpty);
      expect(ds.search('   '), isEmpty);
    });

    test('无匹配返回空列表', () {
      expect(ds.search('不存在的角色名'), isEmpty);
    });

    test('limit 生效', () {
      final results = ds.search('雷', limit: 1);
      expect(results.length, 1);
    });

    test('结果按 id 去重', () {
      // 「雷姆」同时命中 name、nameOriginal、aliases 三条索引项，
      // 但结果中应只出现一次
      final results = ds.search('雷姆');
      final ids = results.map((r) => r.id).toList();
      expect(ids.length, ids.toSet().length);
    });

    test('精确匹配优先于子串匹配', () {
      // 「雷」既是独立角色名，也是「雷姆」的前缀
      final results = ds.search('雷');
      expect(results.first.name, '雷', reason: '精确命中应排在最前');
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
