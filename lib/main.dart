/// 应用入口。
///
/// 职责仅限于：
/// 1. 绑定 Flutter 引擎
/// 2. 初始化时区数据库
/// 3. 初始化通知插件
/// 4. 装载 ProviderScope
///
/// **不在此处做任何业务逻辑**，也不在此处加载数据库——
/// 保持冷启动路径尽量短。
///
/// 当前为骨架实现，TODO 标记的初始化步骤将在 P1/P4 阶段补齐。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;

import 'app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ── 时区初始化 ────────────────────────────────────────────
  // 生日提醒依赖精确的时间计算，必须在任何日期运算前完成。
  tz_data.initializeTimeZones();

  // TODO(P4): 读取设备时区并 tz.setLocalLocation(...)
  //   依赖 flutter_timezone 包：
  //   final name = await FlutterTimezone.getLocalTimezone();
  //   tz.setLocalLocation(tz.getLocation(name));

  // TODO(P4): 初始化 flutter_local_notifications
  //   · 创建通知渠道（kNotificationChannels）
  //   · 注册 onDidReceiveNotificationResponse 回调
  //   · 处理冷启动启动详情

  // TODO(P2): 初始化数据库与数据集导入
  // TODO(P4): 注册 WorkManager 每日补排程任务

  runApp(
    const ProviderScope(
      child: BirthdayBookApp(),
    ),
  );
}
