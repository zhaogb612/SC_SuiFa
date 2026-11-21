/// 设计令牌：文字样式。
///
/// ═══════════════════════════════════════════════════════════════
///  排版原则
/// ═══════════════════════════════════════════════════════════════
///
/// 1. **字号要拉开**：大标题与正文的比例至少 2.5:1。
///    现在最大 42sp、正文 15sp，接近 3:1——
///    这是「有设计感」与「大众脸」最直接的差别。
///
/// 2. **字重只用三档**：400 正文、500 强调、700 标题。
///    过多字重（600/800/900 混用）会显得杂乱。
///
/// 3. **行高随字号收敛**：大字号行高比小（1.15），
///    正文字号行高比大（1.65）。这是排版常识，但常被忽略。
///
/// 4. **数字用等宽**：倒计时、日期等数字变化时不能跳动。
///
/// 设计依据见 `docs/07-UI设计规范.md`。
library;

import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

/// 应用全局文字样式。
abstract final class AppTextStyles {
  // ────────────────────────────────────────────────────────────
  //  展示级（超大，用于倒计时数字）
  // ────────────────────────────────────────────────────────────

  /// 倒计时数字。42sp / 700。
  ///
  /// 这是整个应用最大的文字，刻意与正文拉开 2.8 倍。
  /// 等宽数字保证从 9 变 10 时不会左右跳动。
  static const TextStyle display = TextStyle(
    fontSize: 42,
    fontWeight: FontWeight.w700,
    height: 1.1,
    letterSpacing: -1.2,
    color: AppColors.ink,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// 更大的展示数字（用于详情页）。64sp。
  static const TextStyle displayLarge = TextStyle(
    fontSize: 64,
    fontWeight: FontWeight.w700,
    height: 1.0,
    letterSpacing: -2.4,
    color: AppColors.ink,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  // ────────────────────────────────────────────────────────────
  //  标题级
  // ────────────────────────────────────────────────────────────

  /// 页面大标题。28sp / 700。
  ///
  /// 用 [AppColors.ink] 而非主文字色——
  /// 深墨色让标题真正「压得住」，这是大厂设计的常见手法。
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

  // ────────────────────────────────────────────────────────────
  //  正文级
  // ────────────────────────────────────────────────────────────

  /// 正文。15sp / 400，行高 1.65。
  ///
  /// 行高放大到 1.65 是为中文可读性——中文字面方，
  /// 行距不够会显得密不透风。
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
  ///
  /// 小字号加 0.3 字距会更精致——这是排版细节。
  static const TextStyle label = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w500,
    height: 1.4,
    letterSpacing: 0.3,
    color: AppColors.textSecondary,
  );

  /// 全大写小标签（用于分组标题）。
  static const TextStyle overline = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    height: 1.4,
    letterSpacing: 0.8,
    color: AppColors.textTertiary,
  );

  // ────────────────────────────────────────────────────────────
  //  数字级
  // ────────────────────────────────────────────────────────────

  /// 列表中的天数。18sp / 600，等宽。
  static const TextStyle number = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    height: 1.2,
    letterSpacing: -0.3,
    color: AppColors.ink,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// 小号数字（用于日期、计数）。
  static const TextStyle numberSmall = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    height: 1.3,
    color: AppColors.textSecondary,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}
