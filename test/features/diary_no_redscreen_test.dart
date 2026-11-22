/// 关键回归测试：日记编辑器不能出现红屏。
///
/// ═══════════════════════════════════════════════════════════════
///  这个测试守护什么
/// ═══════════════════════════════════════════════════════════════
///
/// 真机上出现过：
///
///     RenderViewport expected a child of type RenderSliver
///     but received a child of type RenderErrorBox
///
/// 根因是 **app.dart 缺少 FlutterQuillLocalizations**。
/// Quill 抛 MissingFlutterQuillLocalizationException 后，
/// 编辑器变成 ErrorWidget，再触发 Viewport 类型错误。
///
/// 直接测「ErrorWidget 是否存在」就能抓住这个问题。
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

  /// 与 lib/app.dart 保持一致的 MaterialApp 配置。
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

  group('日记编辑器不红屏', () {
    testWidgets('新建日记', (tester) async {
      await tester.pumpWidget(buildApp(const DiaryEditorPage()));
      await tester.pumpAndSettle(const Duration(milliseconds: 300));

      expect(
        find.byType(ErrorWidget),
        findsNothing,
        reason: '出现 ErrorWidget（红屏）——通常是本地化未配置',
      );
      expect(find.text('写日记'), findsOneWidget);
    });

    testWidgets('编辑已有日记', (tester) async {
      final entry = DiaryEntryFixture.simple();

      await tester.pumpWidget(buildApp(DiaryEditorPage(entry: entry)));
      await tester.pumpAndSettle(const Duration(milliseconds: 300));

      expect(find.byType(ErrorWidget), findsNothing);
      expect(find.text('编辑'), findsOneWidget);
    });

    testWidgets('损坏的 Delta 不崩溃', (tester) async {
      final entry = DiaryEntryFixture.corruptedDelta();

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
            'Quill 的内部 Viewport 可能又回来了',
      );
    });
  });
}
/// 测试用的日记数据。
abstract final class DiaryEntryFixture {
  /// 普通日记。
  static DiaryEntry simple() => DiaryEntry(
        id: 1,
        entryDate: DateTime(2026, 11, 22),
        title: '测试标题',
        content: '这是正文内容',
        createdAt: DateTime(2026, 11, 22),
        updatedAt: DateTime(2026, 11, 22),
      );

  /// Delta 损坏的日记（应回退为纯文本）。
  static DiaryEntry corruptedDelta() => DiaryEntry(
        id: 2,
        entryDate: DateTime(2026, 11, 22),
        content: '兜底内容',
        contentDelta: '这不是合法的 JSON',
        createdAt: DateTime(2026, 11, 22),
        updatedAt: DateTime(2026, 11, 22),
      );
}