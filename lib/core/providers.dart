/// 全局 Provider 定义。
///
/// Riverpod 的 Provider 是应用级依赖注入的唯一入口。
/// **禁止在 Widget 中直接 new 服务或 Repository。**
///
/// 结构说明见 `docs/02-架构设计.md` §5。
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/person_repository.dart';
import '../data/services/character_dataset.dart';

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

/// 角色数据集 Provider。
///
/// 由 `main()` 在启动时加载 `assets/data/characters.json` 后注入。
/// 若数据集缺失（见 `assets/data/README.md`），注入空数据集即可，
/// 应用的其他功能不受影响。
final characterDatasetProvider = Provider<CharacterDataset>((ref) {
  return CharacterDataset.empty;
});
