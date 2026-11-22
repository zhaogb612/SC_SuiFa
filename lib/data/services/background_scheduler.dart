/// 后台保活与重排。
///
/// ═══════════════════════════════════════════════════════════════
///  为什么需要这个
/// ═══════════════════════════════════════════════════════════════
///
/// 用户反馈「应用被关掉之后就不通知了」。
///
/// 原因有两层：
///
/// 1. **Android 会清理闹钟**
///    应用进程被系统杀掉（清理后台、重启手机）后，
///    已排程的 AlarmManager 闹钟会被清除。
///    这不是 bug，是 Android 的省电策略。
///
/// 2. **国产 ROM 更激进**
///    小米、华为、OPPO、vivo、荣耀等会主动冻结后台应用，
///    闹钟被清得更彻底。
///
/// ═══════════════════════════════════════════════════════════════
///  解决思路
/// ═══════════════════════════════════════════════════════════════
///
/// 用 WorkManager 注册一个**周期性任务**（最短 15 分钟一次），
/// 每次执行时重新排程提醒。
///
/// 这样即使闹钟被清，最多 15 分钟后会被补回来。
/// 对生日提醒这种「提前几小时提醒都算准时」的场景完全够用。
///
/// 注意：
/// · WorkManager 本身也可能被 ROM 杀掉，但它的存活率远高于
///   普通进程——它走系统 JobScheduler，属于「系统级调度」
/// · 周期任务最短间隔 15 分钟（Android 硬限制），不能更短
/// · 首次排程仍然靠应用启动时执行，WorkManager 只是兜底
library;

import 'package:flutter/foundation.dart';
import 'package:workmanager/workmanager.dart';

import '../database/app_database.dart';
import '../repositories/drift_person_repository.dart';
import 'reminder_service.dart';

/// WorkManager 任务名。
const String kReminderRescheduleTask = 'reminder-reschedule';

/// 周期的任务标识（供取消）。
const String kReminderRescheduleUniqueName = 'sui-jian-reminder-reschedule';

/// 后台调度器。
///
/// 负责注册周期性重排任务。真正的执行在顶层
/// [callbackDispatcher]（WorkManager 要求是顶层函数）。
class BackgroundScheduler {
  /// 注册周期性重排。
  ///
  /// [frequencyHours] 最小 1 小时（Android 对 PeriodicTask 的实际限制，
  /// 虽然文档写 15 分钟，但更短会被系统悄悄拉长）。
  static Future<void> registerPeriodicReschedule({
    int frequencyHours = 6,
  }) async {
    try {
      await Workmanager().initialize(callbackDispatcher);

      await Workmanager().registerPeriodicTask(
        kReminderRescheduleUniqueName,
        kReminderRescheduleTask,
        // 每 6 小时重排一次。
        //
        // 为什么不是 15 分钟：
        // · 生日提醒提前 3 天/当天，6 小时的误差完全可接受
        // · 更频繁会显著增加耗电，用户会卸载
        frequency: Duration(hours: frequencyHours),
        constraints: Constraints(
          // 不要求联网——排程只需读本地数据库
          networkType: NetworkType.notRequired,
        ),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
        backoffPolicy: BackoffPolicy.linear,
        backoffPolicyDelay: const Duration(minutes: 10),
      );

      debugPrint('[BackgroundScheduler] 已注册周期重排任务');
    } catch (e) {
      // 注册失败不影响应用使用，只是后台补排能力缺失
      debugPrint('[BackgroundScheduler] 注册失败: $e');
    }
  }

  /// 取消周期任务。
  static Future<void> cancelPeriodicReschedule() async {
    try {
      await Workmanager().cancelByUniqueName(kReminderRescheduleUniqueName);
    } catch (e) {
      debugPrint('[BackgroundScheduler] 取消失败: $e');
    }
  }
}

/// WorkManager 的回调入口。
///
/// **必须是顶层函数**，且要用 `@pragma('vm:entry-point')` 标记，
/// 否则 Flutter 的 AOT 编译会把它摇树掉，后台任务找不到入口。
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    debugPrint('[WorkManager] 执行任务: $task');

    if (task != kReminderRescheduleTask) {
      return true;
    }

    try {
      // 后台 isolate 里没有 ProviderScope，需要自己装配依赖。
      final database = AppDatabase();
      final repository = DriftPersonRepository(database);
      final service = ReminderService(repository: repository);

      await service.initialize();
      final result = await service.reschedule();

      debugPrint(
        '[WorkManager] 重排完成：${result.count} 条'
        '（${result.exact ? '精确' : '非精确'}）',
      );

      await database.close();
      return true;
    } catch (e) {
      debugPrint('[WorkManager] 重排失败: $e');
      // 返回 false 让 WorkManager 按退避策略重试
      return false;
    }
  });
}
