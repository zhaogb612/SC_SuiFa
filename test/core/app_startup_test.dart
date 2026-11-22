/// 应用启动测试。
///
/// ═══════════════════════════════════════════════════════════════
///  守护「打开就红屏」这类致命问题
/// ═══════════════════════════════════════════════════════════════
///
/// 真机上出现过：
///     ProviderException: Tried to use a provider that is in error state.
///     UnimplementedError: 必须通过 override 注入 SharedPreferences
///
/// 根因：ThemeSettingsNotifier.build() 里 throw UnimplementedError，
/// 而 main() 忘了 override，导致应用一启动就崩溃。
///
/// 这个测试**不注入任何 provider**，直接启动 BirthdayBookApp。
/// 如果还有「必须 override」的硬性要求，测试立刻失败。
library;

import 'package:birthday_book/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('应用能在无注入时启动', () {
    testWidgets('不注入任何 provider 也能启动（降级而非崩溃）', (tester) async {
      // 故意不 override 任何东西。
      // 所有「必须注入」的 provider 都应降级而不是抛异常。
      await tester.pumpWidget(
        const ProviderScope(child: BirthdayBookApp()),
      );

      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.byType(BirthdayBookApp),
        findsOneWidget,
      );
    });

    testWidgets('启动过程不出现 ErrorWidget', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(child: BirthdayBookApp()),
      );

      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.byType(ErrorWidget),
        findsNothing,
        reason: '启动即红屏——某个 provider 仍在 throw',
      );
    });

    testWidgets('渲染出可交互的界面（不是空白）', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(child: BirthdayBookApp()),
      );

      await tester.pump(const Duration(milliseconds: 200));

      // 至少应该有一个 Scaffold（引导页或首页）
      expect(
        find.byType(Scaffold),
        findsWidgets,
        reason: '应用应渲染出界面而非空白',
      );
    });
  });
}
