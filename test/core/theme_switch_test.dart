/// 主题切换的一致性测试。
///
/// ═══════════════════════════════════════════════════════════════
///  守护什么
/// ═══════════════════════════════════════════════════════════════
///
/// 用户反馈：「切到白天模式后，首页/日记/日历还是黑的」。
///
/// 根因：大量页面用 `AppColors.xxx` 静态 getter，
/// 它们**不参与 Flutter 的依赖追踪**——
/// 主题变了但页面不知道要重建，仍渲染旧颜色。
///
/// 修复两处：
/// 1. `AppColors.watch(context)` 让页面订阅主题
/// 2. `KeyedSubtree` 在 app 层强制重建
///
/// 这个测试验证：切换主题后，页面上的实际颜色确实变了。
library;

import 'package:birthday_book/core/constants/app_colors.dart';
import 'package:birthday_book/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() {
    AppColors.syncFromTheme(AppPalette.light);
  });

  group('AppColors.watch 建立依赖', () {
    testWidgets('watch 后主题变化会触发重建', (tester) async {
      var buildCount = 0;
      final palette = ValueNotifier<AppPalette>(AppPalette.light);

      await tester.pumpWidget(
        ValueListenableBuilder<AppPalette>(
          valueListenable: palette,
          builder: (context, p, _) {
            AppColors.syncFromTheme(p);
            return MaterialApp(
              theme: AppTheme.lightTheme().copyWith(extensions: [p]),
              home: Builder(
                builder: (context) {
                  AppColors.watch(context);
                  buildCount++;
                  return ColoredBox(
                    color: AppColors.background,
                    child: const SizedBox.expand(),
                  );
                },
              ),
            );
          },
        ),
      );

      final initialCount = buildCount;
      final lightBg = AppColors.background;

      // 切到深色
      palette.value = AppPalette.dark;
      await tester.pumpAndSettle();

      expect(
        buildCount,
        greaterThan(initialCount),
        reason: '主题变化后应重建',
      );
      expect(
        AppColors.background,
        isNot(lightBg),
        reason: '背景色应该变化',
      );
    });

    testWidgets('ColoredBox 实际渲染的颜色跟随主题', (tester) async {
      final palette = ValueNotifier<AppPalette>(AppPalette.light);

      await tester.pumpWidget(
        ValueListenableBuilder<AppPalette>(
          valueListenable: palette,
          builder: (context, p, _) {
            AppColors.syncFromTheme(p);
            return MaterialApp(
              theme: AppTheme.lightTheme().copyWith(extensions: [p]),
              home: Builder(
                builder: (context) {
                  AppColors.watch(context);
                  return ColoredBox(
                    // 加 Key 精确定位，避免匹配到 Material 内部的 ColoredBox
                    key: const ValueKey('probe'),
                    color: AppColors.background,
                    child: const SizedBox.expand(),
                  );
                },
              ),
            );
          },
        ),
      );

      // 读取实际渲染的颜色
      Color renderedColor() {
        final box = tester.widget<ColoredBox>(
          find.byKey(const ValueKey('probe')),
        );
        return box.color;
      }

      final lightRendered = renderedColor();

      palette.value = AppPalette.dark;
      await tester.pumpAndSettle();

      final darkRendered = renderedColor();

      expect(
        darkRendered,
        isNot(lightRendered),
        reason: '实际渲染的颜色必须变化，'
            '否则用户会看到「切了主题但界面没变」',
      );
      expect(
        darkRendered.computeLuminance(),
        lessThan(lightRendered.computeLuminance()),
        reason: '深色背景应该比浅色暗',
      );
    });
  });

  group('深浅色调色板对比度', () {
    test('浅色模式：文字在背景上可读', () {
      const p = AppPalette.light;
      final contrast = _contrastRatio(p.textPrimary, p.background);
      expect(
        contrast,
        greaterThan(4.5),
        reason: '正文对比度应达到 WCAG AA，实际 $contrast',
      );
    });

    test('深色模式：文字在背景上可读', () {
      const p = AppPalette.dark;
      final contrast = _contrastRatio(p.textPrimary, p.background);
      expect(
        contrast,
        greaterThan(4.5),
        reason: '深色模式正文对比度应达到 WCAG AA，实际 $contrast',
      );
    });

    test('两种模式的 accent 都与自身文字有足够对比', () {
      for (final p in [AppPalette.light, AppPalette.dark]) {
        final contrast = _contrastRatio(p.onAccent, p.accent);
        expect(
          contrast,
          greaterThan(4.5),
          reason: '${p.isDark ? "深色" : "浅色"}模式按钮文字对比度不足，'
              '实际 $contrast —— 这正是「白底白字」的来源',
        );
      }
    });

    test('accent 在深色模式下**不是**白色', () {
      const p = AppPalette.dark;
      // 曾经错误地用 ink 作按钮底色，
      // 而 ink 在深色下是近白，导致白底白字
      expect(
        p.accent.computeLuminance(),
        lessThan(0.5),
        reason: '深色模式的按钮底色必须偏暗',
      );
    });
  });

  group('AppTextStyles 跟随', () {
    test('切换后文字颜色变化', () {
      AppColors.syncFromTheme(AppPalette.light);
      final lightBody = AppColors.textPrimary;

      AppColors.syncFromTheme(AppPalette.dark);
      final darkBody = AppColors.textPrimary;

      expect(darkBody, isNot(lightBody));
    });
  });
}

/// 计算 WCAG 对比度。
double _contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = la > lb ? la : lb;
  final darker = la > lb ? lb : la;
  return (lighter + 0.05) / (darker + 0.05);
}
