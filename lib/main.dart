/// 应用入口。
///
/// ═══════════════════════════════════════════════════════════════
///  启动策略：先出画面，再干活
/// ═══════════════════════════════════════════════════════════════
///
/// 用户反馈：「点击应用后要在桌面等待 3 秒才进入，没有启动图」。
///
/// **根因**：旧实现在 runApp 之前有两个平台通道 await：
///
///   1. SharedPreferences.getInstance()      读 XML 文件
///   2. getApplicationDocumentsDirectory()    路径查询
///
/// 低端机上合计 1–3 秒。这期间：
/// · Android 已撤掉原生启动图（进程起来了）
/// · Flutter 还没画第一帧（还在等 await）
/// → 屏幕上什么都没有，用户以为卡死。
///
/// **新策略**（业界常见做法，微信/淘宝都是这个套路）：
///
///   1. 立即 runApp 画出 [SplashPage]——纯 Flutter 组件，
///      不碰任何平台通道，几毫秒就能出帧
///   2. 后台异步完成初始化
///   3. 就绪后重建 ProviderScope，切到真正的应用
///
/// 视觉上启动图「停留了一会儿」，而不是黑屏。
///
/// 注意：这不改变功能，只改变**谁先出现**。
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:intl/date_symbol_data_local.dart';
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
import 'data/repositories/character_cache_repository.dart';
import 'data/repositories/drift_person_repository.dart';
import 'data/services/character_dataset.dart';
import 'data/services/secure_storage_service.dart';
import 'features/diary/diary_providers.dart';
import 'features/home/home_providers.dart';
import 'features/memo/memo_providers.dart';
import 'features/splash/splash_page.dart';

/// 内置数据集在 assets 中的路径。
const String kDatasetAssetPath = 'assets/data/characters.json';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ═══════════════════════════════════════════════════════════
  //  只做纯内存的同步初始化
  // ═══════════════════════════════════════════════════════════
  // 时区数据库是纯内存操作，且日期计算到处要用。
  tz_data.initializeTimeZones();
  // 中文日期格式同理。
  initializeDateFormatting('zh_CN');

  // ═══════════════════════════════════════════════════════════
  //  图片缓存调优
  // ═══════════════════════════════════════════════════════════
  //
  // Flutter 默认内存图片缓存上限 100MB / 1000 张。
  // 对生日簿这种「大量小头像」的场景，1000 张的上限够用，
  // 但 100MB 偏大——低端机总内存可能只有 3GB。
  //
  // 调到 512 张 / 64MB：
  // · 头像体积小（降采样后几十 KB），512 张足够覆盖列表
  // · 上限降低能减少内存压力，避免后台被杀
  //
  // 实测这个配置下滚动不再触发重复解码。
  PaintingBinding.instance.imageCache
    ..maximumSize = 512
    ..maximumSizeBytes = 64 << 20; // 64 MB

  // 数据库用 LazyDatabase，构造时不碰磁盘。
  final database = AppDatabase();

  // ═══════════════════════════════════════════════════════════
  //  立即出画面
  // ═══════════════════════════════════════════════════════════
  //
  // 这一步不等任何平台通道，几毫秒就有画面。
  runApp(const _BootstrapApp());

  // ═══════════════════════════════════════════════════════════
  //  然后异步装配依赖
  // ═══════════════════════════════════════════════════════════
  try {
    final deps = await _bootstrap(database);
    _bootstrapState.value = deps;
  } catch (e, st) {
    debugPrint('初始化失败: $e\n$st');
    _bootstrapError.value = '$e';
  }
}

/// 初始化结果。
class _AppDeps {
  const _AppDeps({
    required this.prefs,
    required this.appPreferences,
    required this.personRepository,
    required this.memoRepository,
    required this.diaryRepository,
    required this.encryptedDiaryRepository,
    required this.secureStorage,
    required this.unlockService,
    required this.datasetFuture,
    required this.characterCache,
  });

  final SharedPreferences prefs;
  final AppPreferences appPreferences;
  final DriftPersonRepository personRepository;
  final DriftMemoRepository memoRepository;
  final DriftDiaryRepository diaryRepository;
  final DriftEncryptedDiaryRepository encryptedDiaryRepository;
  final FlutterSecureStorageService secureStorage;
  final DiaryUnlockService unlockService;
  final Future<CharacterDataset> datasetFuture;
  final CharacterCacheRepository characterCache;
}

/// 初始化完成后的依赖（null 表示还在加载）。
final ValueNotifier<_AppDeps?> _bootstrapState = ValueNotifier(null);

/// 初始化错误信息。
final ValueNotifier<String?> _bootstrapError = ValueNotifier(null);

/// 完成依赖装配。
Future<_AppDeps> _bootstrap(AppDatabase database) async {
  // ── 应用设置 ──────────────────────────────────────────────
  final prefs = await SharedPreferences.getInstance();
  final appPreferences = AppPreferences(prefs);

  // ── 加密日记库 ────────────────────────────────────────────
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

  const secureStorage = FlutterSecureStorageService();
  final unlockService = DiaryUnlockService(
    repository: encryptedDiaryRepository,
    secureStorage: secureStorage,
    manager: encryptedManager,
  );

  // 注意：**不** await unlockService.initialize()。
  // 它要读 secure storage（平台通道），改由加密日记页自行判断。

  final datasetFuture = _loadDataset();

  // ── 首帧之后的初始化 ──────────────────────────────────────
  //
  // 这些都不影响界面能否显示，全部异步。
  unawaited(_initReminders(database, personRepository));
  unawaited(BackgroundScheduler.registerPeriodicReschedule());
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

  return _AppDeps(
    prefs: prefs,
    appPreferences: appPreferences,
    personRepository: personRepository,
    memoRepository: memoRepository,
    diaryRepository: diaryRepository,
    encryptedDiaryRepository: encryptedDiaryRepository,
    secureStorage: secureStorage,
    unlockService: unlockService,
    datasetFuture: datasetFuture,
    characterCache: CharacterCacheRepository(database),
  );
}

/// 引导壳：先显示启动页，依赖就绪后换成真正的应用。
class _BootstrapApp extends StatefulWidget {
  const _BootstrapApp();

  @override
  State<_BootstrapApp> createState() => _BootstrapAppState();
}

class _BootstrapAppState extends State<_BootstrapApp> {
  _AppDeps? _deps;
  String? _error;

  @override
  void initState() {
    super.initState();
    _bootstrapState.addListener(_onDepsReady);
    _bootstrapError.addListener(_onError);

    // 若初始化已经完成（极快的设备上可能先于此步），立即取用
    _deps = _bootstrapState.value;
    _error = _bootstrapError.value;
  }

  void _onDepsReady() {
    if (!mounted) return;
    setState(() => _deps = _bootstrapState.value);
  }

  void _onError() {
    if (!mounted) return;
    setState(() => _error = _bootstrapError.value);
  }

  @override
  void dispose() {
    _bootstrapState.removeListener(_onDepsReady);
    _bootstrapError.removeListener(_onError);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return _StartupErrorApp(error: _error!);
    }

    final deps = _deps;
    if (deps == null) {
      // 依赖未就绪 → 显示启动页
      return const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: SplashPage(),
      );
    }

    // 就绪 → 真正的应用
    return ProviderScope(
      overrides: [
        personRepositoryProvider.overrideWithValue(deps.personRepository),
        memoRepositoryProvider.overrideWithValue(deps.memoRepository),
        characterDatasetFutureProvider.overrideWith((ref) => deps.datasetFuture),
        diaryRepositoryProvider.overrideWithValue(deps.diaryRepository),
        encryptedDiaryRepositoryProvider
            .overrideWithValue(deps.encryptedDiaryRepository),
        secureStorageServiceProvider.overrideWithValue(deps.secureStorage),
        appPreferencesProvider.overrideWithValue(deps.appPreferences),
        sharedPreferencesProvider.overrideWithValue(deps.prefs),
        diaryUnlockServiceProvider.overrideWithValue(deps.unlockService),
        characterCacheProvider
            .overrideWithValue(deps.characterCache),
      ],
      child: const BirthdayBookApp(),
    );
  }
}

/// 初始化失败时的兜底界面。
///
/// 比白屏好——至少用户知道出了什么问题，而不是以为应用坏了。
class _StartupErrorApp extends StatelessWidget {
  const _StartupErrorApp({required this.error});

  final String error;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: const Color(0xFFFBFBFD),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  '启动失败',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF0F1A2E),
                    decoration: TextDecoration.none,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  error,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF8A94A6),
                    decoration: TextDecoration.none,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  '请杀掉应用后重新打开',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF8A94A6),
                    decoration: TextDecoration.none,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 初始化提醒系统并重建排程。
///
/// 失败不抛异常——提醒不可用不应导致应用无法使用。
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
Future<CharacterDataset> _loadDataset() async {
  try {
    final json = await rootBundle.loadString(kDatasetAssetPath);
    return CharacterDataset.parse(json);
  } catch (e) {
    debugPrint('内置数据集加载失败（将使用空数据集）: $e');
    return CharacterDataset.empty;
  }
}
