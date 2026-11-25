/// 附件 embed 的保存/还原往返测试。
///
/// ═══════════════════════════════════════════════════════════════
///  守护用户反馈的这个 bug
/// ═══════════════════════════════════════════════════════════════
///
/// 「录完之后保存退出，再打开就变成了乱码」
///
/// 根因：CustomBlockEmbed 存进数据库后，
/// Document.fromJson 还原失败 → 静默回退到纯文本 →
/// 纯文本里 embed 位置是 U+FFFC 占位符 → 显示为乱码。
///
/// 这个测试验证 Delta 能完整往返：
/// 保存的 JSON → 解析回来 → 仍是同一个 embed
library;

import 'dart:convert';

import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('附件 embed 往返', () {
    test('音频 embed 存入 Delta 后能解析回来', () {
      final doc = quill.Document();

      final meta = jsonEncode({
        'type': 'sui-jian-audio',
        'path': '/data/rec.m4a',
        'name': 'rec.m4a',
        'seconds': 12,
      });

      final embed = quill.CustomBlockEmbed('sui-jian-audio', meta);

      // 插入 embed
      doc.insert(0, embed);
      doc.insert(1, '\n');

      // 序列化
      final jsonList = doc.toDelta().toJson();
      final encoded = jsonEncode(jsonList);

      // 反序列化
      final restored = quill.Document.fromJson(
        jsonDecode(encoded) as List,
      );

      // 验证 embed 还在
      final delta = restored.toDelta().toJson();
      expect(delta.length, greaterThan(0));

      final hasAudioEmbed = delta.any((op) {
        if (op is! Map) return false;
        final insert = op['insert'];
        return insert is Map && insert.containsKey('sui-jian-audio');
      });

      expect(
        hasAudioEmbed,
        isTrue,
        reason: '还原后音频 embed 必须存在——'
            '这正是「重新打开变乱码」的根因',
      );
    });

    test('纯文本不会产生乱码占位符', () {
      // 旧实现把 content 存成 toPlainText()，
      // embed 会变成 \uFFFC（对象替换字符）——看起来就是乱码。
      final doc = quill.Document();
      doc.insert(0, 'hello');
      final plain = doc.toPlainText();

      expect(plain.contains('\uFFFC'), isFalse);
    });

    test('文档以 embed 结尾时仍能序列化', () {
      final doc = quill.Document();
      final embed = quill.CustomBlockEmbed(
        'sui-jian-file',
        jsonEncode({'path': '/x.pdf', 'name': 'x.pdf'}),
      );

      doc.insert(0, embed);
      // 补一个换行——Quill 要求文档必须以换行结尾
      doc.insert(1, '\n');

      expect(
        () => jsonEncode(doc.toDelta().toJson()),
        returnsNormally,
        reason: '序列化不应抛异常',
      );
    });

    test('多个 embed 混合文本能往返', () {
      final doc = quill.Document();

      doc.insert(0, '第一段');
      doc.insert(3, '\n');

      final audio = quill.CustomBlockEmbed(
        'sui-jian-audio',
        jsonEncode({'path': '/a.m4a', 'name': 'a.m4a', 'seconds': 5}),
      );
      doc.insert(4, audio);
      doc.insert(5, '\n');

      doc.insert(6, '第二段');
      doc.insert(9, '\n');

      final encoded = jsonEncode(doc.toDelta().toJson());
      final restored = quill.Document.fromJson(
        jsonDecode(encoded) as List,
      );

      final delta = restored.toDelta().toJson();
      final embedCount = delta.where((op) {
        if (op is! Map) return false;
        final insert = op['insert'];
        return insert is Map && insert.containsKey('sui-jian-audio');
      }).length;

      expect(embedCount, 1, reason: '混合内容中的 embed 应完整保留');
    });
  });

  group('toPlainText 对 embed 的处理', () {
    test('embed 在纯文本里变成占位符（所以不能只存纯文本）', () {
      final doc = quill.Document();
      final embed = quill.CustomBlockEmbed(
        'sui-jian-audio',
        jsonEncode({'path': '/a.m4a', 'name': 'a.m4a'}),
      );

      doc.insert(0, embed);
      doc.insert(1, '\n');

      final plain = doc.toPlainText();

      // 这就是为什么必须存 contentDelta：
      // 纯文本无法表达 embed，只能放占位符
      expect(
        plain.contains('\uFFFC'),
        isTrue,
        reason: '纯文本会把 embed 变成 U+FFFC 占位符，'
            '这正是用户看到的「乱码」',
      );
    });
  });
}
