/// 日记编辑器回归测试：不许红屏。
///
/// ═══════════════════════════════════════════════════════════════
///  守护两个真机崩溃
/// ═══════════════════════════════════════════════════════════════
///
/// 1. 缺少 FlutterQuillLocalizations
///    → MissingFlutterQuillLocalizationException
///
/// 2. QuillEditor 未设 scrollable: false，与外层滚动嵌套
///    → RenderViewport expected a child of type RenderSliver
///
/// 两者都会让界面变成红色 ErrorWidget。
/// 所以核心断言就是：**页面上不能有 ErrorWidget**。
library;

import 'package:birthday_book/domain/models/diary_entry.dart';
import 'package:birthday_book/features/diary/diary_editor_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart' show FlutterQuillLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('zh_CN');
  });

  /// 与 lib/app.dart 完全一致的 MaterialApp 配置。
  Widget buildApp(Widget home) {
    return ProviderScope(
      child: MaterialApp(
        localizationsDelegates: const [
          FlutterQuillLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('zh', 'CN'), Locale('en')],
        locale: const Locale('zh', 'CN'),
        theme: ThemeData(useMaterial3: true),
        home: home,
      ),
    );
  }

  group('日记编辑器', () {
    testWidgets('新建日记不红屏', (tester) async {
      await tester.pumpWidget(buildApp(const DiaryEditorPage()));
      await tester.pumpAndSettle(const Duration(milliseconds: 300));

      expect(
        find.byType(ErrorWidget),
        findsNothing,
        reason: '出现红屏——检查 Quill 本地化与 scrollable 设置',
      );
      expect(find.text('写日记'), findsOneWidget);
      expect(find.text('标题'), findsOneWidget);
    });

    testWidgets('编辑已有日记不红屏', (tester) async {
      final entry = DiaryEntry(
        id: 1,
        entryDate: DateTime(2026, 11, 22),
        title: '测试标题',
        content: '这是正文内容',
        createdAt: DateTime(2026, 11, 22),
        updatedAt: DateTime(2026, 11, 22),
      );

      await tester.pumpWidget(buildApp(DiaryEditorPage(entry: entry)));
      await tester.pumpAndSettle(const Duration(milliseconds: 300));

      expect(find.byType(ErrorWidget), findsNothing);
      expect(find.text('编辑'), findsOneWidget);
      expect(find.text('测试标题'), findsOneWidget);
    });

    testWidgets('损坏的 Delta 回退为纯文本，不崩溃', (tester) async {
      final entry = DiaryEntry(
        id: 2,
        entryDate: DateTime(2026, 11, 22),
        content: '兜底内容',
        contentDelta: '这不是合法 JSON',
        createdAt: DateTime(2026, 11, 22),
        updatedAt: DateTime(2026, 11, 22),
      );

      await tester.pumpWidget(buildApp(DiaryEditorPage(entry: entry)));
      await tester.pumpAndSettle(const Duration(milliseconds: 300));

      expect(find.byType(ErrorWidget), findsNothing);
    });

    testWidgets('只有一个垂直滚动视图（无嵌套）', (tester) async {
      await tester.pumpWidget(buildApp(const DiaryEditorPage()));
      await tester.pumpAndSettle(const Duration(milliseconds: 300));

      final count = tester
          .widgetList<Scrollable>(find.byType(Scrollable))
          .where((s) => s.axisDirection == AxisDirection.down)
          .length;

      expect(
        count,
        lessThanOrEqualTo(1),
        reason: '发现 $count 个垂直 Scrollable，'
            'Quill 内部 Viewport 又回来了',
      );
    });

    testWidgets('心情标签全部显示', (tester) async {
      await tester.pumpWidget(buildApp(const DiaryEditorPage()));
      await tester.pumpAndSettle(const Duration(milliseconds: 300));

      for (final mood in DiaryMood.values) {
        expect(
          find.text(mood.label),
          findsWidgets,
          reason: '心情「${mood.label}」应显示',
        );
      }
    });

    testWidgets('清单按钮存在且不是 markdown 文本', (tester) async {
      await tester.pumpWidget(buildApp(const DiaryEditorPage()));
      await tester.pumpAndSettle(const Duration(milliseconds: 300));

      // 工具栏有「清单」按钮
      expect(find.text('清单'), findsOneWidget);

      // 关键：页面上不应出现 markdown 语法符号
      // （旧实现会插入字面量 '- [ ] '）
      expect(
        find.textContaining('- [ ]'),
        findsNothing,
        reason: '不应把 markdown 语法暴露给用户',
      );
    });

    testWidgets('底部工具栏按钮存在', (tester) async {
      await tester.pumpWidget(buildApp(const DiaryEditorPage()));
      await tester.pumpAndSettle(const Duration(milliseconds: 300));

      // 工具栏现在是：清单 / 样式 / 图片 / 录音 / 导入文件
      for (final label in ['清单', '样式', '图片', '录音', '导入文件']) {
        expect(
          find.text(label),
          findsOneWidget,
          reason: '工具栏应有「$label」',
        );
      }
    });
  });
}
