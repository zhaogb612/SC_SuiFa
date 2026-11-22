/// 主题模式与动态取色。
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

/// 主题设置的 Notifier。
class ThemeSettingsNotifier extends Notifier<AppThemeSettings> {
  late final SharedPreferences _prefs;

  @override
  AppThemeSettings build() {
    // 由 main() 注入实例
    throw UnimplementedError('必须通过 override 注入 SharedPreferences');
  }

  /// 初始化。
  void init(SharedPreferences prefs) {
    _prefs = prefs;
    final modeName = prefs.getString(ThemePrefKeys.themeMode);
    final mode = AppThemeMode.values.firstWhere(
      (m) => m.name == modeName,
      orElse: () => AppThemeMode.system,
    );
    state = AppThemeSettings(
      mode: mode,
      useDynamicColor:
          prefs.getBool(ThemePrefKeys.useDynamicColor) ?? false,
    );
  }

  /// 设置模式。
  Future<void> setMode(AppThemeMode mode) async {
    state = state.copyWith(mode: mode);
    await _prefs.setString(ThemePrefKeys.themeMode, mode.name);
  }

  /// 设置是否使用动态颜色。
  Future<void> setUseDynamicColor(bool value) async {
    state = state.copyWith(useDynamicColor: value);
    await _prefs.setBool(ThemePrefKeys.useDynamicColor, value);
  }
}

/// 主题设置 Provider。
final themeSettingsProvider =
    NotifierProvider<ThemeSettingsNotifier, AppThemeSettings>(
  ThemeSettingsNotifier.new,
);
