/// 设计令牌：颜色。
///
/// ═══════════════════════════════════════════════════════════════
///  设计理念
/// ═══════════════════════════════════════════════════════════════
///
/// 这份配色刻意**偏离**「到处蓝渐变 + 圆角卡片」的常见 AI 风格。
/// 参考的是 Notion、Linear、Apple 备忘录这类产品的做法：
///
/// 1. **主色克制**：蓝色只用于「需要被注意到的东西」——当前 Tab、
///    关键数字、可点击行动。其余一律用中性色。
/// 2. **靠明度分层，不靠边框**：用三级背景色（纸白 / 浅灰 / 更浅）
///    区分区块，而不是给每个卡片画 1px 边框。边框越少越不廉价。
/// 3. **文字三级就够**：主文字、次级、弱化。不要四五种灰。
/// 4. **保留一个「重色」**：深墨蓝用于标题与关键信息，
///    制造对比度锚点，避免整屏都是浅色发飘。
///
/// 设计依据见 `docs/07-UI设计规范.md`。
library;

import 'package:flutter/material.dart';

/// 应用全局颜色令牌。
abstract final class AppColors {
  // ────────────────────────────────────────────────────────────
  //  背景层级（靠明度分层，不靠边框）
  // ────────────────────────────────────────────────────────────

  /// 页面背景。不是纯白——纯白在 OLED 上刺眼且缺乏质感。
  /// 取一点极淡的暖灰，观感更接近纸质。
  static const Color background = Color(0xFFFBFBFD);

  /// 卡片/承载面。比背景略亮，形成「浮起」的层次。
  static const Color surface = Color(0xFFFFFFFF);

  /// 次级承载面（用于分组、内嵌块）。比背景略深。
  static const Color surfaceSunken = Color(0xFFF2F4F8);

  // ────────────────────────────────────────────────────────────
  //  品牌色（克制使用）
  // ────────────────────────────────────────────────────────────

  /// 品牌蓝。仅用于：选中态、关键数字、主按钮、可点击强调。
  static const Color primary = Color(0xFF2B62D9);

  /// 品牌蓝的浅调。用于选中背景、标签底。
  static const Color primarySoft = Color(0xFFEAF0FE);

  /// 深墨蓝。用于大标题与倒计时数字，制造视觉锚点。
  ///
  /// 这是整套配色里最深的值，不要用于正文。
  static const Color ink = Color(0xFF0F1A2E);

  // ────────────────────────────────────────────────────────────
  //  文字（三级足够）
  // ────────────────────────────────────────────────────────────

  /// 主文字。
  static const Color textPrimary = Color(0xFF1A2233);

  /// 次级文字（说明、时间、辅助）。
  static const Color textSecondary = Color(0xFF6B7789);

  /// 弱化文字（占位、禁用）。对比度仍满足 3:1。
  static const Color textTertiary = Color(0xFF9AA4B2);

  /// 禁用态。
  static const Color textDisabled = Color(0xFFBFC6D0);

  // ────────────────────────────────────────────────────────────
  //  分隔
  // ────────────────────────────────────────────────────────────

  /// 极浅分隔线。只在确实需要时用——大多数场景用间距代替。
  static const Color hairline = Color(0xFFE8ECF2);

  // ────────────────────────────────────────────────────────────
  //  语义色
  // ────────────────────────────────────────────────────────────

  /// 危险操作。
  static const Color danger = Color(0xFFD6423E);

  /// 危险底色。
  static const Color dangerSoft = Color(0xFFFDF1F0);

  /// 成功/已完成。
  static const Color success = Color(0xFF2E9E6B);

  /// 成功底色。
  static const Color successSoft = Color(0xFFEAF7F1);

  // ────────────────────────────────────────────────────────────
  //  反色（用于深色承载面之上）
  // ────────────────────────────────────────────────────────────

  /// 白。
  static const Color white = Color(0xFFFFFFFF);

  /// 完全透明。
  static const Color transparent = Color(0x00000000);

  /// 深色面上的主文字。
  static const Color onInk = Color(0xFFFFFFFF);

  /// 深色面上的次级文字。
  static const Color onInkSecondary = Color(0xB3FFFFFF);

  /// 深色面上的弱化文字。
  static const Color onInkMuted = Color(0x80FFFFFF);

  // ────────────────────────────────────────────────────────────
  //  兼容别名（旧代码引用，逐步迁移）
  // ────────────────────────────────────────────────────────────

  /// @Deprecated 用 [background]
  static const Color scaffold = background;

  /// @Deprecated 用 [primarySoft]
  static const Color primaryLight = primarySoft;

  /// @Deprecated 用 [hairline]
  static const Color divider = hairline;

  /// @Deprecated 用 [onInk]
  static const Color onPrimary = onInk;

  /// @Deprecated 用 [onInkSecondary]
  static const Color onPrimarySecondary = onInkSecondary;

  /// @Deprecated 用 [onInkMuted]
  static const Color onPrimaryMuted = onInkMuted;

  /// @Deprecated 用 [white]
  static const Color onPrimaryFill = Color(0x2EFFFFFF);

  /// @Deprecated 用 [dangerSoft]
  static const Color dangerLight = dangerSoft;
}

/// 品牌渐变。
///
/// **只在「今日寿星」卡片与倒计时进度环使用**。
/// 不再用于按钮、导航栏等大面积区域——
/// 满屏渐变是最典型的「AI 感」来源。
const LinearGradient kBrandGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF2B62D9), Color(0xFF4E8BF5)],
);

/// 深墨渐变。用于需要强对比的承载面（如今日寿星卡片的备选方案）。
const LinearGradient kInkGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF0F1A2E), Color(0xFF20304F)],
);

/// 柔和阴影。
///
/// 极简风格中阴影几乎不可见，只提供微弱的层次提示。
/// 优先用背景色分层，而不是靠阴影堆叠。
const List<BoxShadow> kShadowSoft = [
  BoxShadow(
    color: Color(0x080F1A2E),
    blurRadius: 16,
    offset: Offset(0, 4),
  ),
];

/// 卡片阴影（比 [kShadowSoft] 稍强，用于浮层）。
const List<BoxShadow> kShadowCard = [
  BoxShadow(
    color: Color(0x0A0F1A2E),
    blurRadius: 24,
    offset: Offset(0, 8),
  ),
];
