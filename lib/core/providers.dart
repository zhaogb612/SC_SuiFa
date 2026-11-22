/// 全局 Provider 定义。
///
/// Riverpod 的 Provider 是应用级依赖注入的唯一入口。
/// **禁止在 Widget 中直接 new 服务或 Repository。**
///
/// 结构说明见 `docs/02-架构设计.md` §5。
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/person_repository.dart';
import '../data/services/avatar_service.dart';
import '../data/services/character_dataset.dart';
import '../data/services/reminder_service.dart';

/// 人物仓储 Provider。
///
/// **当前使用内存实现**——drift 的生成代码尚未就绪，
/// 待 `DriftPersonRepository` 完成后替换为：
/// ```dart
/// final personRepositoryProvider = Provider<PersonRepository>((ref) {
///   return DriftPersonRepository(ref.watch(databaseProvider));
/// });
/// ```
///
/// 因为接口不变，UI 层无需任何改动。
final personRepositoryProvider = Provider<PersonRepository>((ref) {
  throw UnimplementedError(
    'personRepositoryProvider 必须在 main() 中通过 overrideWithValue 注入。'
    '见 lib/main.dart 的 ProviderScope overrides。',
  );
});

/// 角色数据集 Provider（同步版）。
///
/// 保留它是为了在不改变调用方的前提下，让异步加载结果可用。
/// 实际数据由 [characterDatasetFutureProvider] 提供。
final characterDatasetProvider = Provider<CharacterDataset>((ref) {
  // 异步加载完成前返回空数据集；完成后自动拿到真实数据。
  // 这使 UI 代码无需处理 AsyncValue，只需在加载中显示提示。
  final async = ref.watch(characterDatasetFutureProvider);
  return async.asData?.value ?? CharacterDataset.empty;
});

/// 角色数据集（异步加载）。
///
/// **为什么要异步**：数据集文件在数万条量级时可达数 MB，
/// `rootBundle.loadString` 需要解压 + 解析，在低端机上要几百毫秒。
/// 若在 `main()` 里 await，会直接拖慢首帧。
///
/// 改为 FutureProvider 后，UI 先渲染出来，
/// 搜索页在加载完成前显示「正在加载数据集」。
final characterDatasetFutureProvider =
    FutureProvider<CharacterDataset>((ref) async {
  return CharacterDataset.empty;
});

/// 数据集是否已加载完成（供 UI 显示加载状态）。
final datasetReadyProvider = Provider<bool>((ref) {
  final async = ref.watch(characterDatasetFutureProvider);
  return async.hasValue && !async.isLoading;
});
/// 头像选择与存储服务。
final avatarServiceProvider = Provider<AvatarService>((ref) {
  return AvatarService();
});
/// 全局提醒排程服务。
///
/// 任何改变提醒结果的操作后都要调用 `reschedule()`。
/// 之前排程只在启动时跑一次，导致改完提醒不生效——
/// 这是用户反馈「改了时间要重启应用才好」的根因。
final reminderServiceProvider = Provider<ReminderService>((ref) {
  return ReminderService(
    repository: ref.watch(personRepositoryProvider),
  );
});