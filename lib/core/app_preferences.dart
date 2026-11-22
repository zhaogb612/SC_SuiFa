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
}

/// 应用设置服务。
class AppPreferences {
  /// 创建服务。
  AppPreferences(this._prefs);

  final SharedPreferences _prefs;

  /// 是否已同意隐私协议。
  bool get privacyAccepted =>
      _prefs.getBool(AppPrefKeys.privacyAccepted) ?? false;

  /// 是否已完成导览。
  bool get onboardingDone =>
      _prefs.getBool(AppPrefKeys.onboardingDone) ?? false;

  /// 是否需要展示引导。
  ///
  /// 隐私协议与导览任一未完成，都需要展示。
  bool get needsOnboarding => !privacyAccepted || !onboardingDone;

  /// 标记隐私协议已同意。
  Future<void> setPrivacyAccepted() async {
    await _prefs.setBool(AppPrefKeys.privacyAccepted, true);
  }

  /// 标记导览已完成。
  Future<void> setOnboardingDone() async {
    await _prefs.setBool(AppPrefKeys.onboardingDone, true);
  }

  /// 是否启用精确提醒。
  bool get exactAlarmEnabled =>
      _prefs.getBool(AppPrefKeys.exactAlarmEnabled) ?? false;

  /// 设置精确提醒开关。
  Future<void> setExactAlarmEnabled(bool value) async {
    await _prefs.setBool(AppPrefKeys.exactAlarmEnabled, value);
  }

  /// 是否已提示过通知权限。
  bool get notificationAsked =>
      _prefs.getBool(AppPrefKeys.notificationAsked) ?? false;

  /// 标记已提示过通知权限。
  Future<void> setNotificationAsked() async {
    await _prefs.setBool(AppPrefKeys.notificationAsked, true);
  }
}

/// 应用设置 Provider。
///
/// 必须在 `main()` 中通过 override 注入已初始化的实例。
final appPreferencesProvider = Provider<AppPreferences>((ref) {
  throw UnimplementedError(
    'appPreferencesProvider 必须在 main() 中注入。',
  );
});

/// 是否需要展示引导流程。
final needsOnboardingProvider = Provider<bool>((ref) {
  return ref.watch(appPreferencesProvider).needsOnboarding;
});
