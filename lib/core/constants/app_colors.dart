/// 应用配色。
///
/// ═══════════════════════════════════════════════════════════════
///  两套并存的机制
/// ═══════════════════════════════════════════════════════════════
///
/// 1. **[AppPalette]**（新）：通过 `ThemeExtension` 挂载，
///    支持浅色/深色/动态取色。新代码应使用它。
///
/// 2. **[AppColors]**（旧）：静态常量，即浅色模式的值。
///    尚未迁移的页面继续用它——**在深色模式下会显示浅色配色**，
///    但至少不会编译失败。
///
/// 迁移策略：逐页把 `AppColors.xxx` 换成
/// `AppPalette.of(context).xxx`，全部完成后删除 AppColors。
///
/// 之所以不做一次性批量替换：第一次尝试用脚本自动改，
/// 结果把 `const` 上下文（如 app_router 的 NavigationDestination）
/// 和嵌套 Widget 的 build 方法改坏了，产生 116 个错误。
/// 颜色迁移必须逐文件人工确认 `const` 位置。
library;

import 'package:flutter/material.dart';

/// 一套完整的配色，支持深色模式与动态取色。
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  /// 创建配色。
  const AppPalette({
    required this.background,
    required this.surface,
    required this.surfaceSunken,
    required this.primary,
    required this.primarySoft,
    required this.ink,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.textDisabled,
    required this.hairline,
    required this.danger,
    required this.dangerSoft,
    required this.success,
    required this.successSoft,
    required this.accent,
    required this.onAccent,
    required this.onInk,
    required this.onInkSecondary,
    required this.onInkMuted,
    required this.isDark,
  });

  // ── 背景层级 ────────────────────────────────────────────────
  final Color background;
  final Color surface;
  final Color surfaceSunken;

  // ── 品牌色 ──────────────────────────────────────────────────
  final Color primary;
  final Color primarySoft;
  final Color ink;

  // ── 文字 ────────────────────────────────────────────────────
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color textDisabled;

  // ── 分隔 ────────────────────────────────────────────────────
  final Color hairline;

  // ── 语义 ────────────────────────────────────────────────────
  final Color danger;
  final Color dangerSoft;
  final Color success;
  final Color successSoft;

  /// 强调面（按钮、FAB 的背景）。
  ///
  /// 与 [ink] 的区别：
  /// · ink 是**文字/图形**的重色，深色模式下会变成近白
  /// · accent 是**面**的颜色，两种模式下都保持深色
  ///
  /// 为什么必须分开：早期 FAB 用 ink 作背景，
  /// 深色模式下 ink 变近白 → 白底白字，完全看不见。
  final Color accent;

  /// accent 面之上的文字色。
  final Color onAccent;

  // ── 深色面之上 ──────────────────────────────────────────────
  final Color onInk;
  final Color onInkSecondary;
  final Color onInkMuted;

  /// 白与透明（便于统一取用）。
  Color get white => const Color(0xFFFFFFFF);
  Color get transparent => const Color(0x00000000);

  /// 是否为深色配色。
  final bool isDark;

  /// 从上下文取当前配色。
  static AppPalette of(BuildContext context) {
    return Theme.of(context).extension<AppPalette>() ?? light;
  }

  /// 浅色配色。
  static const AppPalette light = AppPalette(
    background: Color(0xFFFBFBFD),
    surface: Color(0xFFFFFFFF),
    surfaceSunken: Color(0xFFF2F4F8),
    primary: Color(0xFF2B62D9),
    primarySoft: Color(0xFFEAF0FE),
    ink: Color(0xFF0F1A2E),
    textPrimary: Color(0xFF1A2233),
    textSecondary: Color(0xFF6B7789),
    textTertiary: Color(0xFF9AA4B2),
    textDisabled: Color(0xFFBFC6D0),
    hairline: Color(0xFFE8ECF2),
    danger: Color(0xFFD6423E),
    dangerSoft: Color(0xFFFDF1F0),
    success: Color(0xFF2E9E6B),
    successSoft: Color(0xFFEAF7F1),
    accent: Color(0xFF0F1A2E),
    onAccent: Color(0xFFFFFFFF),
    onInk: Color(0xFFFFFFFF),
    onInkSecondary: Color(0xB3FFFFFF),
    onInkMuted: Color(0x80FFFFFF),
    isDark: false,
  );

  /// 深色配色。
  ///
  /// 不是简单反色：背景用近黑而非纯黑，
  /// 主色提亮以免在深底上发闷。
  static const AppPalette dark = AppPalette(
    background: Color(0xFF0D1117),
    surface: Color(0xFF161B22),
    surfaceSunken: Color(0xFF1C2128),
    primary: Color(0xFF5B8DEF),
    primarySoft: Color(0xFF1A2740),
    ink: Color(0xFFE6EDF3),
    textPrimary: Color(0xFFE6EDF3),
    textSecondary: Color(0xFF8B949E),
    textTertiary: Color(0xFF6E7681),
    textDisabled: Color(0xFF484F58),
    hairline: Color(0xFF21262D),
    danger: Color(0xFFF85149),
    dangerSoft: Color(0xFF2D1517),
    success: Color(0xFF3FB950),
    successSoft: Color(0xFF12261A),
    accent: Color(0xFF30363D),
    onAccent: Color(0xFFE6EDF3),
    onInk: Color(0xFF0D1117),
    onInkSecondary: Color(0xB3000000),
    onInkMuted: Color(0x80000000),
    isDark: true,
  );

  /// 用给定主色替换（用于动态取色）。
  AppPalette withPrimary(Color newPrimary) {
    return copyWith(
      primary: newPrimary,
      primarySoft: Color.alphaBlend(
        newPrimary.withValues(alpha: isDark ? 0.18 : 0.10),
        background,
      ),
    );
  }

  @override
  AppPalette copyWith({
    Color? background,
    Color? surface,
    Color? surfaceSunken,
    Color? primary,
    Color? primarySoft,
    Color? ink,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? textDisabled,
    Color? hairline,
    Color? danger,
    Color? dangerSoft,
    Color? success,
    Color? successSoft,
    Color? accent,
    Color? onAccent,
    Color? onInk,
    Color? onInkSecondary,
    Color? onInkMuted,
    bool? isDark,
  }) {
    return AppPalette(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceSunken: surfaceSunken ?? this.surfaceSunken,
      primary: primary ?? this.primary,
      primarySoft: primarySoft ?? this.primarySoft,
      ink: ink ?? this.ink,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      textDisabled: textDisabled ?? this.textDisabled,
      hairline: hairline ?? this.hairline,
      danger: danger ?? this.danger,
      dangerSoft: dangerSoft ?? this.dangerSoft,
      success: success ?? this.success,
      successSoft: successSoft ?? this.successSoft,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      onInk: onInk ?? this.onInk,
      onInkSecondary: onInkSecondary ?? this.onInkSecondary,
      onInkMuted: onInkMuted ?? this.onInkMuted,
      isDark: isDark ?? this.isDark,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceSunken: Color.lerp(surfaceSunken, other.surfaceSunken, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textTertiary: Color.lerp(textTertiary, other.textTertiary, t)!,
      textDisabled: Color.lerp(textDisabled, other.textDisabled, t)!,
      hairline: Color.lerp(hairline, other.hairline, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerSoft: Color.lerp(dangerSoft, other.dangerSoft, t)!,
      success: Color.lerp(success, other.success, t)!,
      successSoft: Color.lerp(successSoft, other.successSoft, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      onInk: Color.lerp(onInk, other.onInk, t)!,
      onInkSecondary: Color.lerp(onInkSecondary, other.onInkSecondary, t)!,
      onInkMuted: Color.lerp(onInkMuted, other.onInkMuted, t)!,
      isDark: t < 0.5 ? isDark : other.isDark,
    );
  }
}

/// 旧版静态颜色令牌（浅色模式的值）。
///
/// **迁移中**：新代码请用 `AppPalette.of(context)`。
/// 本类保留是为了让尚未迁移的页面继续工作。
/// 颜色令牌（**动态**，随主题切换）。
///
/// ═══════════════════════════════════════════════════════════════
///  为什么是 getter 而非 const
/// ═══════════════════════════════════════════════════════════════
///
/// 这里曾经是一组 `static const` 常量，值是固定浅色。
/// 结果深色模式下有 **200+ 处**引用仍显示浅色，
/// 界面「一半黑一半白」——这是用户实际看到的问题。
///
/// 逐个页面迁移到 `AppPalette.of(context)` 工作量巨大且易错
/// （曾尝试批量替换，把 const 上下文改坏，产生上百个错误）。
///
/// 现在改为 getter：读取全局变量 [_active]，
/// 由 `BirthdayBookApp` 在每次构建时按当前主题同步。
/// 所有旧引用**自动支持深色模式**，无需改一行业务代码。
///
/// 代价：不再是 const，不能用在 `const` 构造里。
abstract final class AppColors {
  /// 当前生效的配色。默认浅色。
  static AppPalette _active = AppPalette.light;

  /// 由 `BirthdayBookApp` 在构建时调用，把当前主题配色同步过来。
  static void syncFromTheme(AppPalette palette) {
    _active = palette;
  }

  /// 当前是否为深色模式。
  static bool get isDark => _active.isDark;

  // ── 背景层级 ────────────────────────────────────────────────
  static Color get background => _active.background;
  static Color get surface => _active.surface;
  static Color get surfaceSunken => _active.surfaceSunken;

  // ── 品牌色 ──────────────────────────────────────────────────
  static Color get primary => _active.primary;
  static Color get primarySoft => _active.primarySoft;
  static Color get ink => _active.ink;

  // ── 文字 ────────────────────────────────────────────────────
  static Color get textPrimary => _active.textPrimary;
  static Color get textSecondary => _active.textSecondary;
  static Color get textTertiary => _active.textTertiary;
  static Color get textDisabled => _active.textDisabled;

  // ── 分隔 ────────────────────────────────────────────────────
  static Color get hairline => _active.hairline;

  // ── 语义 ────────────────────────────────────────────────────
  static Color get danger => _active.danger;
  static Color get dangerSoft => _active.dangerSoft;
  static Color get success => _active.success;
  static Color get successSoft => _active.successSoft;

  // ── 不随主题变的常量 ────────────────────────────────────────
  static const Color white = Color(0xFFFFFFFF);
  static const Color transparent = Color(0x00000000);

  /// 强调面（按钮/FAB 背景）。深色模式下仍是深色，不会变白。
  static Color get accent => _active.accent;

  /// accent 面之上的文字色。
  static Color get onAccent => _active.onAccent;

  static Color get onInk => _active.onInk;
  static Color get onInkSecondary => _active.onInkSecondary;
  static Color get onInkMuted => _active.onInkMuted;

  // ── 兼容别名 ────────────────────────────────────────────────
  static Color get scaffold => background;
  static Color get primaryLight => primarySoft;
  static Color get divider => hairline;
  static Color get onPrimary => onInk;
  static Color get onPrimarySecondary => onInkSecondary;
  static Color get onPrimaryMuted => onInkMuted;
  static Color get onPrimaryFill =>
      _active.isDark ? const Color(0x2E000000) : const Color(0x2EFFFFFF);
  static Color get dangerLight => dangerSoft;

  /// 取当前主题配色。
  static AppPalette of(BuildContext context) => AppPalette.of(context);

  /// 在页面 build 开头调用，让本 Widget 订阅主题变化。
  ///
  /// ═══════════════════════════════════════════════════════
  ///  为什么需要
  /// ═══════════════════════════════════════════════════════
  ///
  /// AppColors.xxx 是静态 getter，Flutter 的依赖追踪
  /// **看不到**它读了什么。所以主题变化时这些页面不会重建。
  ///
  /// 调用本方法后，本 Widget 会订阅 Theme.of(context)，
  /// 主题一变就重建，颜色自然更新。
  ///
  /// 用法：
  /// `dart
  /// Widget build(BuildContext context) {
  ///   AppColors.watch(context);   // ← 加这一行
  ///   return Scaffold(...);
  /// }
  /// `
  ///
  /// 注意：这依赖 [AppPalette] 挂在 ThemeData.extensions 里
  /// （已由 AppTheme._build 完成）。
  static void watch(BuildContext context) {
    // 读取 ThemeExtension —— 建立依赖
    AppPalette.of(context);
    // 同时订阅 ThemeData 本身，确保 themeMode 切换也能触发
    Theme.of(context);
  }
}
/// 品牌渐变（浅色）。
const LinearGradient kBrandGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF2B62D9), Color(0xFF4E8BF5)],
);
