/// 应用入口。
///
/// 职责仅限于：
/// 1. 绑定 Flutter 引擎
/// 2. 初始化时区数据库
/// 3. 加载内置数据集
/// 4. 装配依赖并启动 UI
///
/// **不在此处做业务逻辑**，保持冷启动路径尽量短。
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;

import 'app.dart';
import 'core/app_preferences.dart';
import 'core/providers.dart';
import 'core/theme/theme_settings.dart';
import 'data/services/data_health_check.dart';
import 'data/services/background_scheduler.dart';
import 'data/services/reminder_service.dart';
import 'data/database/app_database.dart';
import 'data/database/encrypted_database.dart';
import 'data/repositories/diary_unlock_service.dart';
import 'data/repositories/drift_diary_repository.dart';
import 'data/repositories/drift_memo_repository.dart';
import 'data/repositories/drift_person_repository.dart';
import 'data/services/character_dataset.dart';
import 'data/services/notification_service.dart';
import 'data/services/reminder_planner.dart';
import 'data/services/secure_storage_service.dart';
import 'features/diary/diary_providers.dart';
import 'features/memo/memo_providers.dart';

/// 内置数据集在 assets 中的路径。
const String kDatasetAssetPath = 'assets/data/characters.json';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ═══════════════════════════════════════════════════════════
  //  启动性能约定
  //
  //  首帧之前的每一个 await 都会直接拖慢启动。实测发现
  //  `secureStorage.read()` 与 `rootBundle.loadString()` 各自
  //  要走一次平台通道 / 解压，在低端机上合计数百毫秒。
  //
  //  因此这里的原则是：
  //    · 只做「没有它 UI 就画不出来」的同步初始化
  //    · 其余全部改为惰性：需要时才加载
  // ═══════════════════════════════════════════════════════════

  // 时区数据库是纯内存操作，开销小且日期计算到处都要用，保留同步。
  tz_data.initializeTimeZones();

  // 中文日期格式同理，是纯内存的表加载。
  initializeDateFormatting('zh_CN');

  // ── 数据库 ────────────────────────────────────────────────
  // 用 LazyDatabase 打开，构造时不碰磁盘，首次查询才真正连接。
  final database = AppDatabase();

  // ── 数据自检 ──────────────────────────────────────────────
  // 清理历史遗留的非法生日记录（如「0 月 0 日」）。
  // 放在 runApp 之后异步执行，不拖慢启动。
  //
  // 早期版本因为搜索结果用 month=0 占位、补详情失败后直接入库，
  // 产生了这类坏数据。现在除了堵住入口，还要清理存量。

  // ── 应用设置 ──────────────────────────────────────────────
  // SharedPreferences 要读一个 XML 文件，有几十毫秒开销，
  // 但它决定「要不要显示引导页」——没它无法决定首帧画什么，
  // 所以只能在这里 await。
  //
  // 这是首帧前保留的唯一平台通道调用，其他都已改为惰性。
  final prefs = await SharedPreferences.getInstance();
  final appPreferences = AppPreferences(prefs);

  // 加密日记库：不打开，用户进入加密日记模块时才解锁。
  final docsDir = (await getApplicationDocumentsDirectory()).path;
  final encryptedManager = EncryptedDatabaseManager(
    databasePath: resolveEncryptedDbPath(docsDir),
  );

  // ── 仓储装配 ──────────────────────────────────────────────
  final personRepository = DriftPersonRepository(database);
  final memoRepository = DriftMemoRepository(database);
  final diaryRepository = DriftDiaryRepository(database);
  final encryptedDiaryRepository =
      DriftEncryptedDiaryRepository(manager: encryptedManager);

  final secureStorage = const FlutterSecureStorageService();
  final unlockService = DiaryUnlockService(
    repository: encryptedDiaryRepository,
    secureStorage: secureStorage,
    manager: encryptedManager,
  );

  // 注意：这里**不再** await unlockService.initialize()。
  // 它内部要读 secure storage（平台通道），会阻塞首帧。
  // 改由加密日记页在打开时自行判断（见 EncryptedDiaryPage.initState）。

  // 数据集同理：改为异步加载，UI 先出来再填入搜索结果。
  // 用 FutureProvider 承接，加载完成前搜索页显示「加载中」。
  final datasetFuture = _loadDataset();

  runApp(
    ProviderScope(
      overrides: [
        personRepositoryProvider.overrideWithValue(personRepository),
        memoRepositoryProvider.overrideWithValue(memoRepository),
        characterDatasetFutureProvider.overrideWith((ref) => datasetFuture),
        diaryRepositoryProvider.overrideWithValue(diaryRepository),
        encryptedDiaryRepositoryProvider
            .overrideWithValue(encryptedDiaryRepository),
        secureStorageServiceProvider.overrideWithValue(secureStorage),
        appPreferencesProvider.overrideWithValue(appPreferences),
        // 主题设置需要 prefs 才能读取已保存的模式
        sharedPreferencesProvider.overrideWithValue(prefs),
        diaryUnlockServiceProvider.overrideWithValue(unlockService),
      ],
      child: const BirthdayBookApp(),
    ),
  );

  // ═══════════════════════════════════════════════════════════
  //  首帧之后再初始化提醒
  //
  //  通知插件初始化要走平台通道（创建通知渠道、注册回调），
  //  若放在 runApp 之前会直接拖慢启动。
  //
  //  但它又必须完成，否则提醒永远不响——
  //  这正是上一版的问题：main() 里根本没有初始化通知。
  //
  //  折中方案：runApp 之后异步执行，不阻塞首帧。
  //  代价是用户若在初始化完成前立刻杀掉应用，
  //  本次不会排程——但下次启动会补上。
  // ═══════════════════════════════════════════════════════════
  unawaited(_initReminders(database, personRepository));

  // ═══════════════════════════════════════════════════════════
  //  注册周期性后台重排
  // ═══════════════════════════════════════════════════════════
  //
  // 解决「应用被关闭后不通知」：
  // Android 杀掉应用进程时会清除已排程的闹钟。
  // WorkManager 每 6 小时唤醒一次重新排程，
  // 即使闹钟被清也能补回来。
  unawaited(BackgroundScheduler.registerPeriodicReschedule());

  // 数据自检：清理历史遗留的非法生日记录。
  // 与提醒初始化一样放在首帧之后，不阻塞启动。
  unawaited(
    DataHealthCheck(repository: personRepository)
        .cleanupInvalidBirthdays()
        .then((result) {
      if (result.hasCleanup) {
        debugPrint(
          '已清理 ${result.removedCount} 条非法记录：'
          '${result.removedNames.join("、")}',
        );
      }
    }),
  );
}

/// 初始化提醒系统并重建排程。
///
/// 失败不抛异常——提醒不可用不应导致应用无法使用。
///
/// 注意：这里只做**首次排程**。之后的任何变更
/// （改提醒时间、加人物、删人物）都由 `ReminderService`
/// 在各处主动触发重排，不需要重启应用。
Future<void> _initReminders(
  AppDatabase database,
  DriftPersonRepository repository,
) async {
  try {
    final service = ReminderService(repository: repository);
    await service.initialize();
    final result = await service.reschedule();

    debugPrint(
      '提醒初始化完成：排程 ${result.count} 条'
      '（${result.exact ? '精确' : '非精确'}模式）',
    );
  } catch (e, st) {
    debugPrint('提醒初始化失败（不影响其他功能）: $e\n$st');
  }
}
/// 加载内置角色数据集。
///
/// **容错策略**：数据集缺失或损坏时返回空数据集，
/// 应用仍可正常使用（只是搜索不到内置角色）。
/// 这比因资源缺失而白屏要好得多。
Future<CharacterDataset> _loadDataset() async {
  try {
    final json = await rootBundle.loadString(kDatasetAssetPath);
    return CharacterDataset.parse(json);
  } catch (e) {
    // 使用 debugPrint 而非 print，避免生产构建中输出。
    debugPrint('内置数据集加载失败（将使用空数据集）: $e');
    return CharacterDataset.empty;
  }
}
