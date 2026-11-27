/// 应用级设置（持久化的开关与状态）。
///
/// 用 `shared_preferences` 保存轻量的布尔值/字符串，
/// 不适合放数据库的简单状态都放这里。
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 应用设置的键名。
abstract final class AppPrefKeys {
  /// 是否已同意隐私协议。
  static const String privacyAccepted = 'privacy_accepted';

  /// 是否已完成功能导览。
  static const String onboardingDone = 'onboarding_done';

  /// 是否启用精确提醒。
  static const String exactAlarmEnabled = 'exact_alarm_enabled';

  /// 是否已提示过通知权限。
  static const String notificationAsked = 'notification_asked';

  /// 加密日记的自动锁定时长（秒）。
  ///
  /// 0 表示切到后台立即锁定。
  static const String autoLockSeconds = 'auto_lock_seconds';

  /// 是否在列表里显示人物类型标签（动漫角色 / 身边的人）。
  static const String showPersonKindTag = 'show_person_kind_tag';

}

/// 应用设置服务。
class AppPreferences {
  /// 创建服务。
  AppPreferences(this._prefs);

  /// 可为 null——未注入时所有操作降级为空操作。
  final SharedPreferences? _prefs;

  /// 是否已同意隐私协议。
  bool get privacyAccepted =>
      _prefs?.getBool(AppPrefKeys.privacyAccepted) ?? false;

  /// 是否已完成导览。
  bool get onboardingDone =>
      _prefs?.getBool(AppPrefKeys.onboardingDone) ?? false;

  /// 是否需要展示引导。
  ///
  /// 隐私协议与导览任一未完成，都需要展示。
  bool get needsOnboarding => !privacyAccepted || !onboardingDone;

  /// 标记隐私协议已同意。
  Future<void> setPrivacyAccepted() async {
    await _prefs?.setBool(AppPrefKeys.privacyAccepted, true);
  }

  /// 标记导览已完成。
  Future<void> setOnboardingDone() async {
    await _prefs?.setBool(AppPrefKeys.onboardingDone, true);
  }

  /// 是否启用精确提醒。
  bool get exactAlarmEnabled =>
      _prefs?.getBool(AppPrefKeys.exactAlarmEnabled) ?? false;

  /// 设置精确提醒开关。
  Future<void> setExactAlarmEnabled(bool value) async {
    await _prefs?.setBool(AppPrefKeys.exactAlarmEnabled, value);
  }

  /// 是否已提示过通知权限。
  bool get notificationAsked =>
      _prefs?.getBool(AppPrefKeys.notificationAsked) ?? false;

  /// 标记已提示过通知权限。
  Future<void> setNotificationAsked() async {
    await _prefs?.setBool(AppPrefKeys.notificationAsked, true);
  }

  /// 加密日记自动锁定时长。
  ///
  /// 默认 5 秒——足够快速切出去看一眼通知，
  /// 又不至于把手机放下后还留着明文。
  /// 0 表示立即锁定。
  int get autoLockSeconds =>
      _prefs?.getInt(AppPrefKeys.autoLockSeconds) ?? 5;

  /// 设置自动锁定时长。
  Future<void> setAutoLockSeconds(int seconds) async {
    await _prefs?.setInt(AppPrefKeys.autoLockSeconds, seconds);
  }

  /// 是否显示人物类型标签。
  ///
  /// 默认开启——大部分人用来区分角色与身边人是需要的；
  /// 觉得多余的可以在设置里关掉。
  bool get showPersonKindTag =>
      _prefs?.getBool(AppPrefKeys.showPersonKindTag) ?? true;

  /// 设置是否显示类型标签。
  Future<void> setShowPersonKindTag(bool value) async {
    await _prefs?.setBool(AppPrefKeys.showPersonKindTag, value);
  }

}

/// 应用设置 Provider。
///
/// ═══════════════════════════════════════════════════════════════
///  ⚠️ 这里曾经 throw UnimplementedError
/// ═══════════════════════════════════════════════════════════════
///
/// 早期版本强制要求 `main()` 注入，看起来「更严谨」。
/// 实际后果：只要某处忘了注入，应用一启动就
/// `ProviderException: Tried to use a provider that is in error state`
/// ——整个界面变成红色错误框。
///
/// 现在改为返回一个 prefs 为 null 的降级实例：
/// · 所有读取返回默认值（未同意隐私协议 → 显示引导）
/// · 所有写入变成空操作
/// · 应用正常启动，只是设置不持久化
///
/// 「宁可降级，不要崩溃」。
final appPreferencesProvider = Provider<AppPreferences>((ref) {
  return AppPreferences(null);
});

/// 是否需要展示引导流程。
final needsOnboardingProvider = Provider<bool>((ref) {
  return ref.watch(appPreferencesProvider).needsOnboarding;
});
