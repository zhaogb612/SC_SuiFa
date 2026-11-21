/// 文字样式令牌。
///
/// 字号阶梯见 `docs/07-UI设计规范.md` §3。
/// 所有文本必须使用此处的样式，不得在 Widget 内联 Text.
library;

import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

/// 应用全局文字样式。
abstract final class AppTextStyles {
  /// 倒计时大数字。48sp / 800 字重。
  ///
  /// 使用等宽数字（`tabularFigures`），避免数字变化时宽度跳动。
  static const TextStyle display = TextStyle(
    fontSize: 48,
    fontWeight: FontWeight.w800,
    height: 56 / 48,
    color: AppColors.textPrimary,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// 页面标题。28sp / 700 字重。
  static const TextStyle h1 = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    height: 36 / 28,
    color: AppColors.textPrimary,
  );

  /// 区块标题。22sp / 600 字重。
  static const TextStyle h2 = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w600,
    height: 30 / 22,
    color: AppColors.textPrimary,
  );

  /// 卡片标题。18sp / 600 字重。
  static const TextStyle h3 = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    height: 26 / 18,
    color: AppColors.textPrimary,
  );

  /// 正文。15sp / 400 字重。
  static const TextStyle body = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 24 / 15,
    color: AppColors.textPrimary,
  );

  /// 强调正文。15sp / 600 字重。
  static const TextStyle bodyStrong = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    height: 24 / 15,
    color: AppColors.textPrimary,
  );

  /// 辅助说明。13sp / 400 字重。
  static const TextStyle caption = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    height: 20 / 13,
    color: AppColors.textSecondary,
  );

  /// 标签、角标。11sp / 500 字重。
  static const TextStyle label = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w500,
    height: 16 / 11,
    color: AppColors.textSecondary,
  );
}
