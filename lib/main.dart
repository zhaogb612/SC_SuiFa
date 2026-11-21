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

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:path_provider/path_provider.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;

import 'app.dart';
import 'core/providers.dart';
import 'data/database/app_database.dart';
import 'data/database/encrypted_database.dart';
import 'data/repositories/diary_unlock_service.dart';
import 'data/repositories/drift_diary_repository.dart';
import 'data/repositories/drift_person_repository.dart';
import 'data/services/character_dataset.dart';
import 'data/services/secure_storage_service.dart';
import 'features/diary/diary_providers.dart';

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

  // 加密日记库：不打开，用户进入加密日记模块时才解锁。
  final docsDir = (await getApplicationDocumentsDirectory()).path;
  final encryptedManager = EncryptedDatabaseManager(
    databasePath: resolveEncryptedDbPath(docsDir),
  );

  // ── 仓储装配 ──────────────────────────────────────────────
  final personRepository = DriftPersonRepository(database);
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
        characterDatasetFutureProvider.overrideWith((ref) => datasetFuture),
        diaryRepositoryProvider.overrideWithValue(diaryRepository),
        encryptedDiaryRepositoryProvider
            .overrideWithValue(encryptedDiaryRepository),
        secureStorageServiceProvider.overrideWithValue(secureStorage),
        diaryUnlockServiceProvider.overrideWithValue(unlockService),
      ],
      child: const BirthdayBookApp(),
    ),
  );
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
