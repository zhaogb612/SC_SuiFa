/// 通知服务。
///
/// 封装 `flutter_local_notifications`，对外提供业务语义的接口。
/// 上层（Repository / UI）不应直接接触插件 API。
///
/// **API 说明**：flutter_local_notifications **23.x 起全部改为命名参数**
/// （`initialize({settings: ...})`、`zonedSchedule({id: ...})`、
///  `cancel({id: ...})`）。网上大量 17.x/18.x 的示例用的是位置参数，
/// 直接照抄会编译失败。
///
/// 设计与约束见 `docs/05-提醒系统.md`。
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show WidgetsBinding;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../core/constants/app_channels.dart';
import 'reminder_scheduler.dart';

/// 通知服务接口。
abstract interface class NotificationService {
  /// 初始化插件、创建渠道、注册回调。
  ///
  /// 必须在 `runApp()` 之前调用。
  Future<void> initialize();

  /// 请求通知权限（Android 13+）。
  ///
  /// 返回是否获得授权。**不应在启动时调用**——
  /// 只在用户首次添加生日后触发。
  Future<bool> requestPermission();

  /// 当前是否已获得通知权限。
  Future<bool> hasPermission();

  /// 排程一条提醒。
  ///
  /// [id] 由调用方提供，便于与数据库记录对应。
  /// [exact] 为 false 时使用非精确闹钟（误差约 ±15 分钟）。
  Future<void> schedule(int id, PlannedReminder reminder, {required bool exact});

  /// 取消指定 ID 的通知。
  Future<void> cancel(int notificationId);

  /// 取消所有已排程通知。
  Future<void> cancelAll();

  /// 查询当前仍处于排程中的通知 ID 列表。
  Future<List<int>> pendingIds();

  /// 立刻发一条测试通知（验证通知链路是否通畅）。
  Future<void> showTest();
}

/// 基于 `flutter_local_notifications` 的实现。
///
/// **注意**：本类只能在真实设备/模拟器上工作。
/// 单元测试请使用假实现（见 `test/data/fake_notification_service.dart`）。
class LocalNotificationService implements NotificationService {
  /// 创建服务。
  LocalNotificationService({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  bool _initialized = false;

  /// 通知点击回调。由 `main()` 注入，用于跳转到人物详情。
  void Function(String payload)? onNotificationTap;

  @override
  Future<void> initialize() async {
    if (_initialized) return;

    // 1. 初始化时区数据库
    tz_data.initializeTimeZones();
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } catch (e) {
      // 取不到时区时退回 UTC。提醒时间会有偏移，但应用不崩溃。
      debugPrint('无法获取设备时区，回退到 UTC: $e');
      tz.setLocalLocation(tz.getLocation('UTC'));
    }

    // 2. 初始化插件（23.x 为命名参数）
    const initSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );

    await _plugin.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: _handleResponse,
    );

    // 3. 创建通知渠道
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      for (final channel in kNotificationChannels) {
        await android.createNotificationChannel(channel);
      }
    }

    // 4. 处理冷启动（应用被通知唤起）
    final launchDetails = await _plugin.getNotificationAppLaunchDetails();
    if (launchDetails?.didNotificationLaunchApp ?? false) {
      final payload = launchDetails!.notificationResponse?.payload;
      if (payload != null && payload.isNotEmpty) {
        // 延后到首帧之后，确保路由已就绪
        WidgetsBinding.instance.addPostFrameCallback((_) {
          onNotificationTap?.call(payload);
        });
      }
    }

    _initialized = true;
  }

  void _handleResponse(NotificationResponse response) {
    final payload = response.payload;
    if (payload == null || payload.isEmpty) return;
    onNotificationTap?.call(payload);
  }

  @override
  Future<bool> requestPermission() async {
    final plugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (plugin == null) return false;
    final granted = await plugin.requestNotificationsPermission();
    return granted ?? false;
  }

  @override
  Future<bool> hasPermission() async {
    final plugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (plugin == null) return false;
    final granted = await plugin.areNotificationsEnabled();
    return granted ?? false;
  }

  @override
  Future<void> schedule(
    int id,
    PlannedReminder reminder, {
    required bool exact,
  }) async {
    if (!_initialized) {
      throw StateError('请先调用 initialize()');
    }

    // 精确模式需要 SCHEDULE_EXACT_ALARM 权限。
    // ⚠️ 非精确模式必须**显式**指定：省略该参数时不同 Android 版本
    // 的默认行为不一致（见 docs/05-提醒系统.md §3.3）。
    final mode = exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;

    final fireAt = tz.TZDateTime.from(reminder.fireAt, tz.local);
    if (!fireAt.isAfter(tz.TZDateTime.now(tz.local))) {
      // 时间已过，跳过（避免插件抛异常）
      return;
    }

    final isSameDay = reminder.isSameDay;
    final channelId = isSameDay
        ? AppChannelIds.birthdayToday
        : AppChannelIds.birthdayReminder;

    await _plugin.zonedSchedule(
      id: id,
      title: reminder.title,
      body: reminder.body,
      scheduledDate: fireAt,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          isSameDay ? '今日寿星' : '生日提醒',
          channelDescription:
              isSameDay ? '当天有多人生日时的汇总提醒' : '在生日当天或提前几天提醒你',
          importance:
              isSameDay ? Importance.defaultImportance : Importance.high,
          priority: isSameDay ? Priority.defaultPriority : Priority.high,
          autoCancel: true,
        ),
      ),
      androidScheduleMode: mode,
      payload: reminder.payload,
      // 生日是年度循环，用 DateTimeComponents.dateAndTime 让系统每年
      // 自动重复，可大幅减少排程数量。
      // 注意：这里仍以显式排程为主，此参数作为额外兜底。
      matchDateTimeComponents: null,
    );
  }

  @override
  Future<void> cancel(int notificationId) async {
    await _plugin.cancel(id: notificationId);
  }

  @override
  Future<void> cancelAll() async {
    await _plugin.cancelAll();
  }

  @override
  Future<List<int>> pendingIds() async {
    final pending = await _plugin.pendingNotificationRequests();
    return pending.map((p) => p.id).toList();
  }

  @override
  Future<void> showTest() async {
    await _plugin.show(
      id: 999999,
      title: '岁笺 · 测试提醒',
      body: '如果你看到这条通知，说明提醒功能正常。',
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'test_channel',
          '测试提醒',
          channelDescription: '用于验证提醒功能是否正常',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
    );
  }
}
