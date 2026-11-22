/// 主题模式与动态取色设置。
///
/// 支持三种模式：跟随系统 / 浅色 / 深色，
/// 以及 Android 12+ 的动态取色（Material You）。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 主题模式。
enum AppThemeMode {
  /// 跟随系统。
  system('跟随系统'),

  /// 浅色。
  light('浅色'),

  /// 深色。
  dark('深色');

  const AppThemeMode(this.label);

  /// 显示名称。
  final String label;

  /// 转为 Flutter 的 ThemeMode。
  ThemeMode get themeMode => switch (this) {
        AppThemeMode.system => ThemeMode.system,
        AppThemeMode.light => ThemeMode.light,
        AppThemeMode.dark => ThemeMode.dark,
      };
}

/// 主题设置。
@immutable
class AppThemeSettings {
  /// 创建设置。
  const AppThemeSettings({
    required this.mode,
    required this.useDynamicColor,
  });

  /// 模式。
  final AppThemeMode mode;

  /// 是否使用动态取色。
  final bool useDynamicColor;

  /// 默认设置。
  static const defaults = AppThemeSettings(
    mode: AppThemeMode.system,
    useDynamicColor: false,
  );

  /// 复制并修改。
  AppThemeSettings copyWith({
    AppThemeMode? mode,
    bool? useDynamicColor,
  }) {
    return AppThemeSettings(
      mode: mode ?? this.mode,
      useDynamicColor: useDynamicColor ?? this.useDynamicColor,
    );
  }
}

/// 主题设置的持久化键。
abstract final class ThemePrefKeys {
  static const String themeMode = 'theme_mode';
  static const String useDynamicColor = 'use_dynamic_color';
}

/// SharedPreferences 实例 Provider。
///
/// 在 `main()` 中通过 override 注入真实实例。
/// 若未注入（测试环境等），返回 null，
/// 主题设置退化为默认值而**不会崩溃**。
final sharedPreferencesProvider = Provider<SharedPreferences?>((ref) => null);

/// 主题设置的 Notifier。
///
/// ═══════════════════════════════════════════════════════════════
///  ⚠️ 这个 build() 曾经 throw UnimplementedError
/// ═══════════════════════════════════════════════════════════════
///
/// 早期版本在 [build] 里直接抛异常，强制要求调用方 override。
/// 结果：某次忘了注入，`app.dart` 里 watch 这个 provider
/// 立刻崩溃，**整个应用一打开就是红屏**。
///
/// 现在改为：拿不到 prefs 时返回默认值。
/// 应用照常启动，只是用默认主题。
/// 这是「宁可降级，不要崩溃」。
class ThemeSettingsNotifier extends Notifier<AppThemeSettings> {
  SharedPreferences? get _prefs => ref.read(sharedPreferencesProvider);

  @override
  AppThemeSettings build() {
    // prefs 已在 main() 里 await 好，这里是纯内存读取。
    final prefs = ref.watch(sharedPreferencesProvider);
    if (prefs == null) return AppThemeSettings.defaults;

    final modeName = prefs.getString(ThemePrefKeys.themeMode);
    final mode = AppThemeMode.values.firstWhere(
      (m) => m.name == modeName,
      orElse: () => AppThemeMode.system,
    );

    return AppThemeSettings(
      mode: mode,
      useDynamicColor: prefs.getBool(ThemePrefKeys.useDynamicColor) ?? false,
    );
  }

  /// 设置模式。
  Future<void> setMode(AppThemeMode mode) async {
    state = state.copyWith(mode: mode);
    await _prefs?.setString(ThemePrefKeys.themeMode, mode.name);
  }

  /// 设置是否使用动态颜色。
  Future<void> setUseDynamicColor(bool value) async {
    state = state.copyWith(useDynamicColor: value);
    await _prefs?.setBool(ThemePrefKeys.useDynamicColor, value);
  }
}

/// 主题设置 Provider。
final themeSettingsProvider =
    NotifierProvider<ThemeSettingsNotifier, AppThemeSettings>(
  ThemeSettingsNotifier.new,
);
