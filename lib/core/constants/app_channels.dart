/// 通知渠道配置。
///
/// Android 8.0+ 要求所有通知归属某个渠道。
/// **渠道一旦创建，其重要性只能由用户在系统设置中修改，应用无法降级。**
/// 因此首次创建时必须设置正确。
///
/// 设计依据见 `docs/05-提醒系统.md`。
library;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// 通知渠道 ID 常量。
abstract final class AppChannelIds {
  /// 生日提醒（当天 / 提前）。
  static const String birthdayReminder = 'birthday_reminder';

  /// 今日寿星汇总。
  static const String birthdayToday = 'birthday_today';

  /// 系统通知（版本更新、备份提示）。
  static const String systemQuiet = 'system_quiet';
}

/// 渠道定义列表。
///
/// 在应用启动时调用 [FlutterLocalNotificationsPlugin.createNotificationChannel]
/// 逐项注册。重复注册同一 ID 不会重置用户已修改的设置。
const List<AndroidNotificationChannel> kNotificationChannels = [
  AndroidNotificationChannel(
    AppChannelIds.birthdayReminder,
    '生日提醒',
    description: '在生日当天或提前几天提醒你',
    importance: Importance.high,
    playSound: true,
    enableVibration: true,
  ),
  AndroidNotificationChannel(
    AppChannelIds.birthdayToday,
    '今日寿星',
    description: '当天有多人生日时的汇总提醒',
    importance: Importance.defaultImportance,
    playSound: true,
  ),
  AndroidNotificationChannel(
    AppChannelIds.systemQuiet,
    '应用通知',
    description: '版本更新与数据备份提示',
    importance: Importance.low,
    playSound: false,
  ),
];

/// 调度相关的全局常量。
abstract final class ReminderConfig {
  /// 排程窗口：只安排未来这么多天内的提醒。
  ///
  /// 60 天是平衡点：太短则用户长期不开应用会漏提醒，
  /// 太长则排程数量大且用户改动难以及时生效。
  static const int schedulingHorizonDays = 60;

  /// 全局排程上限。
  ///
  /// 三星的 AlarmManager 实现存在 500 条上限，超过会抛异常。
  /// 设为 200 留足余量。
  static const int maxScheduledNotifications = 200;

  /// 默认提醒：提前天数列表。
  static const List<int> defaultOffsetDays = [3, 0];

  /// 默认提醒时间（分钟数）：09:00。
  static const int defaultMinuteOfDay = 9 * 60;

  /// 自动上锁延迟（秒）。
  static const int defaultLockTimeoutSeconds = 30;
}
