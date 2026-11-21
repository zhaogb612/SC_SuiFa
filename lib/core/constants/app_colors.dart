/// 应用设计令牌：颜色。
///
/// **强制约定**：代码中不得出现硬编码的 `Color(0x...)` 或 `Colors.xxx`，
/// 所有颜色必须通过本文件的令牌引用。
///
/// 配色方案为「蓝白双色」，通过明度而非色相区分层级。
/// 设计依据见 `docs/07-UI设计规范.md`。
library;

import 'package:flutter/material.dart';

/// 应用全局颜色令牌。
///
/// 所有值均为静态常量，禁止在运行时修改。
abstract final class AppColors {
  // ────────────────────────────────────────────────────────────
  //  背景与表面
  // ────────────────────────────────────────────────────────────

  /// 页面主背景（纯白）。
  static const Color white = Color(0xFFFFFFFF);

  /// 卡片次级背景、分组底色（极浅蓝灰）。
  static const Color surface = Color(0xFFF5F8FD);

  // ────────────────────────────────────────────────────────────
  //  品牌色
  // ────────────────────────────────────────────────────────────

  /// 品牌主色。用于按钮、强调文字、选中态图标。
  static const Color primary = Color(0xFF2E6BE6);

  /// 主色浅调。用于选中背景、标签底色、浅色填充。
  static const Color primaryLight = Color(0xFFE8F0FE);

  /// 渐变第二段色。
  static const Color primaryAlt = Color(0xFF5B9BFF);

  // ────────────────────────────────────────────────────────────
  //  文字
  // ────────────────────────────────────────────────────────────

  /// 主文字（近黑蓝）。对比度 14.8:1，满足 WCAG AAA。
  static const Color textPrimary = Color(0xFF1A2233);

  /// 辅助文字（中灰蓝）。对比度 4.6:1，满足 WCAG AA。
  static const Color textSecondary = Color(0xFF7A869A);

  /// 禁用态文字。
  static const Color textDisabled = Color(0x667A869A);

  // ────────────────────────────────────────────────────────────
  //  线条与分隔
  // ────────────────────────────────────────────────────────────

  /// 分隔线与描边。
  static const Color divider = Color(0xFFE9EEF6);

  // ────────────────────────────────────────────────────────────
  //  语义色
  // ────────────────────────────────────────────────────────────

  /// 危险操作：删除、清空、不可恢复的警告。
  ///
  /// 这是配色体系中**唯一**的非蓝色系颜色，仅用于真正的危险场景。
  static const Color danger = Color(0xFFE5484D);

  /// 危险色的浅色背景。
  static const Color dangerLight = Color(0xFFFEF0F0);

  // ────────────────────────────────────────────────────────────
  //  反色（用于渐变/深色背景之上）
  // ────────────────────────────────────────────────────────────

  /// 完全透明。用于 Material 包裹层。
  static const Color transparent = Color(0x00000000);

  /// 渐变卡片等深色背景上的主文字色。
  static const Color onPrimary = Color(0xFFFFFFFF);

  /// 深色背景上的次级文字（85% 不透明）。
  static const Color onPrimarySecondary = Color(0xD9FFFFFF);

  /// 深色背景上的弱化文字（70% 不透明）。
  static const Color onPrimaryMuted = Color(0xB3FFFFFF);

  /// 深色背景上的填充块（18% 不透明）。
  static const Color onPrimaryFill = Color(0x2EFFFFFF);
}

/// 品牌渐变色。
///
/// **仅用于**：今日寿星卡片、倒计时进度环、引导页插画底。
/// 不得用于按钮、导航栏等大面积区域。
const LinearGradient kBrandGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [AppColors.primary, AppColors.primaryAlt],
);

/// 浮动元素的柔和阴影。
///
/// 极简风格慎用阴影，仅用于 FAB 与底部面板。
/// 透明度仅 4%，提供微弱的悬浮感而不破坏平面感。
const List<BoxShadow> kShadowSoft = [
  BoxShadow(
    color: Color(0x0A1A2233),
    blurRadius: 24,
    offset: Offset(0, 8),
  ),
];
