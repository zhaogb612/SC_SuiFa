/// 文字样式令牌。
///
/// 颜色取自 [AppColors]（浅色模式）。
/// 深色模式下的文字颜色由 ThemeData.textTheme 提供，
/// 新代码建议用 `Theme.of(context).textTheme.xxx` 而非直接引用本类。
library;

import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

/// 应用全局文字样式。
abstract final class AppTextStyles {
  // ── 展示级 ──────────────────────────────────────────────────

  /// 倒计时数字。42sp / 700。
  static const TextStyle display = TextStyle(
    fontSize: 42,
    fontWeight: FontWeight.w700,
    height: 1.1,
    letterSpacing: -1.2,
    color: AppColors.ink,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// 超大展示数字。64sp。
  static const TextStyle displayLarge = TextStyle(
    fontSize: 64,
    fontWeight: FontWeight.w700,
    height: 1.0,
    letterSpacing: -2.4,
    color: AppColors.ink,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  // ── 标题级 ──────────────────────────────────────────────────

  /// 页面大标题。28sp / 700。
  static const TextStyle h1 = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    height: 1.2,
    letterSpacing: -0.6,
    color: AppColors.ink,
  );

  /// 区块标题。20sp / 600。
  static const TextStyle h2 = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w600,
    height: 1.3,
    letterSpacing: -0.3,
    color: AppColors.ink,
  );

  /// 卡片标题。16sp / 600。
  static const TextStyle h3 = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.35,
    letterSpacing: -0.15,
    color: AppColors.textPrimary,
  );

  // ── 正文级 ──────────────────────────────────────────────────

  /// 正文。15sp / 400，行高 1.65。
  static const TextStyle body = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 1.65,
    color: AppColors.textPrimary,
  );

  /// 强调正文。15sp / 500。
  static const TextStyle bodyStrong = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w500,
    height: 1.5,
    color: AppColors.textPrimary,
  );

  /// 说明文字。13sp / 400。
  static const TextStyle caption = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    height: 1.55,
    color: AppColors.textSecondary,
  );

  /// 小标签。11sp / 500，带字距。
  static const TextStyle label = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w500,
    height: 1.4,
    letterSpacing: 0.3,
    color: AppColors.textSecondary,
  );

  /// 全大写小标签。
  static const TextStyle overline = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    height: 1.4,
    letterSpacing: 0.8,
    color: AppColors.textTertiary,
  );

  // ── 数字级 ──────────────────────────────────────────────────

  /// 列表天数。18sp / 600，等宽。
  static const TextStyle number = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    height: 1.2,
    letterSpacing: -0.3,
    color: AppColors.ink,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// 小号数字。
  static const TextStyle numberSmall = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    height: 1.3,
    color: AppColors.textSecondary,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}
