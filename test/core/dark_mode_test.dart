/// 深色模式测试。
///
/// ═══════════════════════════════════════════════════════════════
///  守护什么
/// ═══════════════════════════════════════════════════════════════
///
/// 用户反馈「深色模式下有很大一部分是白的」。
///
/// 根因：`AppColors` 原本是一组 `static const`，
/// 值是固定浅色，200+ 处引用在深色下仍显示浅色。
///
/// 现在改为动态 getter，由 `AppColors.syncFromTheme` 切换。
/// 这个测试验证：同步深色调色板后，AppColors 真的变深了。
library;

import 'package:birthday_book/core/constants/app_colors.dart';
import 'package:birthday_book/core/theme/app_text_styles.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // 每个测试后恢复浅色，避免互相影响
  tearDown(() {
    AppColors.syncFromTheme(AppPalette.light);
  });

  group('AppColors 动态切换', () {
    test('默认是浅色', () {
      AppColors.syncFromTheme(AppPalette.light);

      expect(AppColors.isDark, isFalse);
      expect(AppColors.background, AppPalette.light.background);
      expect(AppColors.textPrimary, AppPalette.light.textPrimary);
    });

    test('切到深色后所有令牌都变', () {
      AppColors.syncFromTheme(AppPalette.dark);

      expect(AppColors.isDark, isTrue);
      expect(AppColors.background, AppPalette.dark.background);
      expect(AppColors.surface, AppPalette.dark.surface);
      expect(AppColors.textPrimary, AppPalette.dark.textPrimary);
      expect(AppColors.primary, AppPalette.dark.primary);
      expect(AppColors.hairline, AppPalette.dark.hairline);
    });

    test('深色的背景确实比浅色暗', () {
      AppColors.syncFromTheme(AppPalette.light);
      final lightBg = AppColors.background.computeLuminance();

      AppColors.syncFromTheme(AppPalette.dark);
      final darkBg = AppColors.background.computeLuminance();

      expect(
        darkBg,
        lessThan(lightBg),
        reason: '深色背景亮度应低于浅色',
      );
    });

    test('深色的主文字颜色足够亮（可读）', () {
      AppColors.syncFromTheme(AppPalette.dark);
      final lum = AppColors.textPrimary.computeLuminance();

      expect(
        lum,
        greaterThan(0.5),
        reason: '深色模式下文字应接近白色，实际亮度 $lum',
      );
    });

    test('可以来回切换', () {
      AppColors.syncFromTheme(AppPalette.dark);
      expect(AppColors.isDark, isTrue);

      AppColors.syncFromTheme(AppPalette.light);
      expect(AppColors.isDark, isFalse);
    });
  });

  group('AppTextStyles 跟随主题', () {
    test('深色模式下正文颜色变亮', () {
      AppColors.syncFromTheme(AppPalette.light);
      final lightBody = AppTextStyles.body.color!;

      AppColors.syncFromTheme(AppPalette.dark);
      final darkBody = AppTextStyles.body.color!;

      expect(darkBody, isNot(lightBody));
      expect(
        darkBody.computeLuminance(),
        greaterThan(lightBody.computeLuminance()),
        reason: '深色模式下文字应更亮',
      );
    });

    test('标题在深色下用亮色', () {
      AppColors.syncFromTheme(AppPalette.dark);
      expect(
        AppTextStyles.h1.color!.computeLuminance(),
        greaterThan(0.5),
      );
    });
  });

  group('AppPalette 定义完整性', () {
    test('深色调色板的所有颜色都非空', () {
      const d = AppPalette.dark;
      expect(d.background, isNotNull);
      expect(d.surface, isNotNull);
      expect(d.primary, isNotNull);
      expect(d.ink, isNotNull);
      expect(d.textPrimary, isNotNull);
      expect(d.textSecondary, isNotNull);
      expect(d.textTertiary, isNotNull);
      expect(d.hairline, isNotNull);
      expect(d.danger, isNotNull);
      expect(d.success, isNotNull);
    });

    test('深色的 isDark 为 true，浅色为 false', () {
      expect(AppPalette.dark.isDark, isTrue);
      expect(AppPalette.light.isDark, isFalse);
    });
  });
}
