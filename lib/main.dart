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

  // ── 时区初始化 ────────────────────────────────────────────
  // 生日提醒依赖精确的时间计算，必须在任何日期运算前完成。
  tz_data.initializeTimeZones();

  // TODO(P4): 读取设备时区并 tz.setLocalLocation(...)
  //   依赖 flutter_timezone：
  //   final name = await FlutterTimezone.getLocalTimezone();
  //   tz.setLocalLocation(tz.getLocation(name));

  // ── 加载内置数据集 ────────────────────────────────────────
  final dataset = await _loadDataset();

  // ── 数据库 ────────────────────────────────────────────────
  // 主数据库（人物、提醒、普通日记）
  final database = AppDatabase();

  // 加密日记库：此时不打开，用户进入加密日记模块时才解锁。
  // 路径与主库同目录，便于统一备份与清理。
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

  // 判断是否已设置过密码，决定 UI 显示「设置密码」还是「解锁」
  await unlockService.initialize();

  // ── 中文日期格式 ──────────────────────────────────────────
  // DiaryEntry 的日期显示用 DateFormat('...', 'zh_CN')，
  // 必须先初始化对应的 locale 数据，否则会抛异常。
  initializeDateFormatting('zh_CN');

  runApp(
    ProviderScope(
      overrides: [
        personRepositoryProvider.overrideWithValue(personRepository),
        characterDatasetProvider.overrideWithValue(dataset),
        diaryRepositoryProvider.overrideWithValue(diaryRepository),
        encryptedDiaryRepositoryProvider
            .overrideWithValue(encryptedDiaryRepository),
        secureStorageServiceProvider.overrideWithValue(secureStorage),
        diaryUnlockServiceProvider.overrideWithValue(unlockService),
      ],
      child: const BirthdayBookApp(),
    ),
  );

  // TODO(P4): 初始化通知插件并创建渠道
  // TODO(P4): 注册 WorkManager 每日补排程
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
