/// 应用主题。
///
/// 基于 [AppColors] 与 [AppTextStyles] 构建 [ThemeData]。
///
/// 设计取向：**低对比、少装饰、重排版**。
/// 大厂风格的特点是「看起来什么都没做，但每个间距都对」——
/// 因此这里刻意去掉边框、阴影、渐变，把表现力交给字号与留白。
library;

import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/app_sizes.dart';
import 'app_text_styles.dart';

/// 主题构建入口。
abstract final class AppTheme {
  /// 亮色主题。
  /// 构建浅色主题。
  static ThemeData lightTheme({Color? dynamicPrimary}) {
    final p = dynamicPrimary == null
        ? AppPalette.light
        : AppPalette.light.withPrimary(dynamicPrimary);
    return _build(p);
  }

  /// 构建深色主题。
  static ThemeData darkTheme({Color? dynamicPrimary}) {
    final p = dynamicPrimary == null
        ? AppPalette.dark
        : AppPalette.dark.withPrimary(dynamicPrimary);
    return _build(p);
  }

  /// 兼容旧代码。
  static ThemeData get light => lightTheme();

  static ThemeData _build(AppPalette p) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: p.primary,
      brightness: p.isDark ? Brightness.dark : Brightness.light,
    ).copyWith(
      primary: p.primary,
      surface: p.surface,
      onSurface: p.textPrimary,
      outline: p.hairline,
      error: p.danger,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: p.background,
      canvasColor: p.background,

      // 把配色挂到主题扩展，供 AppPalette.of(context) 使用
      extensions: [p],

      // ═══════════════════════════════════════════════════════
      //  以下几项必须显式设置
      // ═══════════════════════════════════════════════════════
      //
      // Material 3 的默认值在深色模式下不会自动跟随我们的调色板：
      // · cardColor / dividerColor 默认是白色系
      // · bottomSheetTheme / popupMenuTheme 未设置时用 surfaceContainer
      //   （M3 的动态派生色），结果弹窗是浅灰白
      //
      // 用户反馈「暗黑模式下有些按钮背景还是白的，弹窗也是」，
      // 就是这几项缺失导致的。
      cardColor: p.surface,
      dividerColor: p.hairline,
      disabledColor: p.textDisabled,
      hintColor: p.textTertiary,
      focusColor: p.primary.withValues(alpha: 0.12),
      hoverColor: p.primary.withValues(alpha: 0.06),

      // 底部弹窗（时间选择器、动作菜单都用它）
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: p.surface,
        modalBarrierColor: Colors.black.withValues(alpha: 0.45),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.xl),
          ),
        ),
      ),

      // 弹出菜单（设置页的排序菜单等）
      popupMenuTheme: PopupMenuThemeData(
        color: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(color: p.hairline),
        ),
        textStyle: AppTextStyles.body,
      ),

      // 时间/日期选择器
      timePickerTheme: TimePickerThemeData(
        backgroundColor: p.surface,
        dialBackgroundColor: p.surfaceSunken,
        hourMinuteColor: p.surfaceSunken,
        hourMinuteTextColor: p.textPrimary,
        dialHandColor: p.primary,
        dialTextColor: p.textSecondary,
        entryModeIconColor: p.textSecondary,
        helpTextStyle: AppTextStyles.label.copyWith(
          color: p.textSecondary,
        ),
      ),

      datePickerTheme: DatePickerThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: p.surface,
        headerForegroundColor: p.textPrimary,
      ),

      // 底部导航（应用主框架用）
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: p.primarySoft,
        elevation: 0,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return AppTextStyles.label.copyWith(
            color: selected ? p.primary : p.textTertiary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? p.primary : p.textSecondary,
            size: 22,
          );
        }),
      ),

      // 滚动条
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStateProperty.all(
          p.isDark ? p.textDisabled : p.textTertiary,
        ),
        radius: const Radius.circular(4),
        thickness: WidgetStateProperty.all(3),
      ),

      // 复选框 / 单选 / 滑条
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return p.primary;
          return Colors.transparent;
        }),
        checkColor: WidgetStateProperty.all(p.onInk),
        side: BorderSide(color: p.textTertiary, width: 1.5),
      ),

      sliderTheme: SliderThemeData(
        activeTrackColor: p.primary,
        inactiveTrackColor: p.hairline,
        thumbColor: p.primary,
        overlayColor: p.primary.withValues(alpha: 0.12),
      ),

      // 工具提示
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: p.isDark ? p.surfaceSunken : p.accent,
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        textStyle: AppTextStyles.caption.copyWith(
          color: p.isDark ? p.textPrimary : p.onAccent,
        ),
      ),

      // 分隔线由下方统一的 dividerTheme 设置，此处不重复

      // 关闭 Material 的默认墨水波纹扩散到整个卡片
      splashFactory: InkSparkle.splashFactory,

      appBarTheme: AppBarTheme(
        backgroundColor: p.background,
        surfaceTintColor: p.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        toolbarHeight: AppSizes.appBarHeight,
        titleTextStyle: AppTextStyles.h3,
        iconTheme: IconThemeData(
          color: p.textPrimary,
          size: 22,
        ),
      ),

      textTheme: TextTheme(
        displayLarge: AppTextStyles.displayLarge,
        displayMedium: AppTextStyles.display,
        headlineLarge: AppTextStyles.h1,
        headlineMedium: AppTextStyles.h2,
        titleLarge: AppTextStyles.h3,
        bodyLarge: AppTextStyles.body,
        bodyMedium: AppTextStyles.caption,
        labelLarge: AppTextStyles.label,
        labelSmall: AppTextStyles.overline,
      ),

      dividerTheme: DividerThemeData(
        color: p.hairline,
        thickness: 1,
        space: 1,
      ),

      // 主按钮：深墨色而非蓝色。
      // 蓝色按钮满屏都是，深墨更沉稳，也更能突出可点击性。
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: p.accent,
          foregroundColor: p.onAccent,
          disabledBackgroundColor: p.hairline,
          disabledForegroundColor: p.textTertiary,
          elevation: 0,
          minimumSize: Size.fromHeight(AppSizes.buttonHeight),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          textStyle: AppTextStyles.bodyStrong.copyWith(
            color: p.onAccent,
          ),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.textPrimary,
          minimumSize: Size.fromHeight(AppSizes.buttonHeight),
          side: BorderSide(color: p.hairline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          textStyle: AppTextStyles.bodyStrong,
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.primary,
          textStyle: AppTextStyles.bodyStrong.copyWith(
            color: p.primary,
            fontSize: 14,
          ),
        ),
      ),

      // 输入框：无边框，只在聚焦时出现一条底线。
      // 这是 Notion / Linear 的标志性做法——去掉所有装饰框。
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.surface,
        contentPadding: EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: p.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: p.danger),
        ),
        hintStyle: AppTextStyles.body.copyWith(
          color: p.textTertiary,
        ),
        labelStyle: AppTextStyles.caption,
      ),

      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return p.white;
          return p.white;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return p.primary;
          return p.hairline;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return p.primary;
          }
          return p.hairline;
        }),
      ),

      // 卡片：无边框、无阴影。靠背景色分层。
      cardTheme: CardThemeData(
        color: p.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
      ),

      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: p.surface,
        selectedItemColor: p.primary,
        unselectedItemColor: p.textTertiary,
        elevation: 0,
        type: BottomNavigationBarType.fixed,
        selectedLabelStyle: AppTextStyles.label,
        unselectedLabelStyle: AppTextStyles.label,
      ),

      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: p.accent,
        foregroundColor: p.onAccent,
        elevation: 0,
        highlightElevation: 0,
      ),

      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.isDark ? p.surfaceSunken : p.accent,
        contentTextStyle: AppTextStyles.body.copyWith(
          color: p.isDark ? p.textPrimary : p.onAccent,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        elevation: 0,
      ),

      dialogTheme: DialogThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: p.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        titleTextStyle: AppTextStyles.h3,
        contentTextStyle: AppTextStyles.body,
      ),

      listTileTheme: ListTileThemeData(
        iconColor: p.textSecondary,
        textColor: p.textPrimary,
      ),

      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: p.primary,
        linearTrackColor: p.hairline,
      ),
    );
  }
}
