/// 列表显示相关的偏好设置。
///
/// ═══════════════════════════════════════════════════════════════
///  为什么单独一个 Notifier
/// ═══════════════════════════════════════════════════════════════
///
/// 用户要求：「在设置当中添加这个功能的开启和关闭相关设置」
/// （指人物列表里的类型小标签）。
///
/// 这类偏好不属于主题、也不属于通知，单独放一个 Notifier 更清楚。
/// 将来要加「显示倒计时 / 显示年龄」这类开关，都归到这里。
///
/// 设计要点：
/// · build() 读 prefs，**为 null 时返回默认值而不是抛异常**
///   （之前 ThemeSettingsNotifier 因为 throw 导致过启动白屏）
/// · 改值后立即写盘，同时更新 state 触发 UI 重建
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_preferences.dart';

/// 列表显示设置。
class DisplaySettings {
  /// 创建设置。
  const DisplaySettings({
    this.showPersonKindTag = true,
  });

  /// 是否在列表里显示人物类型标签（动漫角色 / 身边的人）。
  final bool showPersonKindTag;

  /// 复制并修改。
  DisplaySettings copyWith({bool? showPersonKindTag}) {
    return DisplaySettings(
      showPersonKindTag: showPersonKindTag ?? this.showPersonKindTag,
    );
  }
}

/// 列表显示设置 Notifier。
class DisplaySettingsNotifier extends Notifier<DisplaySettings> {
  @override
  DisplaySettings build() {
    final prefs = ref.watch(appPreferencesProvider);
    // 降级：prefs 里没有值时用默认值，不抛异常
    return DisplaySettings(
      showPersonKindTag: prefs.showPersonKindTag,
    );
  }

  /// 设置是否显示类型标签。
  Future<void> setShowPersonKindTag(bool value) async {
    state = state.copyWith(showPersonKindTag: value);
    final prefs = ref.read(appPreferencesProvider);
    await prefs.setShowPersonKindTag(value);
  }
}

/// 列表显示设置 Provider。
final displaySettingsProvider =
    NotifierProvider<DisplaySettingsNotifier, DisplaySettings>(
  DisplaySettingsNotifier.new,
);
