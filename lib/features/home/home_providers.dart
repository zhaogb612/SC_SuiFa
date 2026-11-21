/// 生日簿功能的 Provider。
///
/// 这些 Provider 把 Repository 的数据暴露给 UI，
/// 并在数据变化时自动触发重建。
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/utils/birthday_calculator.dart';
import '../../data/services/character_dataset.dart';
import '../../data/services/remote_character_service.dart';
import '../../domain/models/birthday_countdown.dart';
import '../../domain/models/person.dart';
import '../../domain/models/reminder_rule.dart';

/// 全部人物，已按「距下次生日」排序。
///
/// 排序逻辑在 Repository 层完成，UI 直接渲染即可。
final personListProvider = StreamProvider<List<Person>>((ref) {
  final repo = ref.watch(personRepositoryProvider);
  return repo.watchAll();
});

/// 今日寿星。
final todayPersonsProvider = StreamProvider<List<Person>>((ref) {
  final repo = ref.watch(personRepositoryProvider);
  return repo.watchToday();
});

/// 某个人物的详情。
final personDetailProvider = FutureProvider.family<Person?, int>((ref, id) {
  final repo = ref.watch(personRepositoryProvider);
  return repo.findById(id);
});

/// 某个人物的提醒规则。
final personRulesProvider =
    FutureProvider.family<List<ReminderRule>, int>((ref, personId) {
  final repo = ref.watch(personRepositoryProvider);
  return repo.rulesOf(personId);
});

/// 把人物与其倒计时组合在一起，方便列表直接渲染。
///
/// 这是 UI 层最常用的数据结构。
class PersonWithCountdown {
  /// 创建组合对象。
  const PersonWithCountdown({required this.person, required this.countdown});

  /// 人物。
  final Person person;

  /// 倒计时描述。
  final BirthdayCountdown countdown;
}

/// 供列表渲染的数据。
///
/// 在 Provider 层完成「人物 + 天数」的组合与分组，
/// 避免在每个 Widget 的 build 里重复计算。
final personListWithCountdownProvider =
    Provider<AsyncValue<List<PersonWithCountdown>>>((ref) {
  final asyncList = ref.watch(personListProvider);
  final now = DateTime.now();

  return asyncList.whenData((list) {
    return list.map((p) {
      final days = BirthdayCalculator.daysUntil(
        month: p.birthMonth,
        day: p.birthDay,
        now: now,
      );
      return PersonWithCountdown(
        person: p,
        countdown: BirthdayCountdown.fromDays(days),
      );
    }).toList();
  });
});

/// 搜索角色。
///
/// 策略（按 `remote_character_service.dart` 的设计）：
/// 1. 先查本地数据集（约 600 条，毫秒级、离线可用）
/// 2. 本地**完全无结果**且用户输入非空时，才走线上兜底
/// 3. 线上结果同样做相关性过滤，避免返回无关热门角色
///
/// 返回的是组合结果，UI 可据此显示「本地」/「线上」分区。
final characterSearchProvider =
    FutureProvider.family<SearchOutcome, String>((ref, keyword) async {
  final trimmed = keyword.trim();
  if (trimmed.isEmpty) {
    return const SearchOutcome(
      local: [],
      remote: [],
      state: SearchState.idle,
    );
  }

  final dataset = ref.watch(characterDatasetProvider);

  // 本地搜索
  final localHits = dataset
      .search(trimmed, limit: 30)
      .map(CharacterRecordView.fromRecord)
      .toList();

  if (localHits.isNotEmpty) {
    return SearchOutcome(
      local: localHits,
      remote: const [],
      state: SearchState.localOnly,
    );
  }

  // 本地无结果 → 线上兜底
  final remote = ref.watch(remoteCharacterServiceProvider);
  try {
    final result = await remote.search(trimmed, localDataset: dataset);
    return SearchOutcome(
      local: const [],
      remote: result.records
          .map(CharacterRecordView.fromRecord)
          .toList(),
      state: result.records.isEmpty
          ? SearchState.notFound
          : SearchState.remoteOnly,
      remoteError: result.error,
    );
  } catch (e) {
    return SearchOutcome(
      local: const [],
      remote: const [],
      state: SearchState.notFound,
      remoteError: '线上搜索失败：$e',
    );
  }
});

/// 搜索状态的来源。
enum SearchState {
  /// 未输入。
  idle,

  /// 只命中本地。
  localOnly,

  /// 本地无，线上命中。
  remoteOnly,

  /// 都没找到。
  notFound,
}

/// 一次搜索的完整结果。
class SearchOutcome {
  /// 创建结果。
  const SearchOutcome({
    required this.local,
    required this.remote,
    required this.state,
    this.remoteError,
  });

  /// 本地命中的角色。
  final List<CharacterRecordView> local;

  /// 线上查到的角色。
  final List<CharacterRecordView> remote;

  /// 结果来源状态。
  final SearchState state;

  /// 线上搜索的错误信息（若有）。
  final String? remoteError;

  /// 是否为空。
  bool get isEmpty => local.isEmpty && remote.isEmpty;
}

/// 线上角色搜索服务。
final remoteCharacterServiceProvider =
    Provider<RemoteCharacterService>((ref) {
  return const AniListSearchService();
});

/// 搜索结果中使用的视图对象。
///
/// 与 `CharacterRecord` 分离，是为了让 UI 层不直接依赖
/// 数据层的类型，也便于将来加「是否已添加」等 UI 状态。
class CharacterRecordView {
  /// 创建视图对象。
  const CharacterRecordView({
    required this.id,
    required this.name,
    required this.originalName,
    required this.aliases,
    required this.avatar,
    required this.birthdayLabel,
    required this.month,
    required this.day,
    this.source,
  });

  /// 复合 ID。
  final String id;

  /// 显示名。
  final String name;

  /// 原名。
  final String? originalName;

  /// 别名。
  final List<String> aliases;

  /// 头像 URL。
  final String? avatar;

  /// 「M 月 D 日」格式化生日。
  final String birthdayLabel;

  /// 出生月份。添加人物时需要用它构造 Person。
  final int month;

  /// 出生日。
  final int day;

  /// 数据来源标识（`bgm` / `anilist`）。
  final String? source;

  /// 从数据集记录构造。
  factory CharacterRecordView.fromRecord(CharacterRecord rec) {
    return CharacterRecordView(
      id: rec.id,
      name: rec.name,
      originalName: rec.nameOriginal,
      aliases: rec.aliases,
      avatar: rec.avatar,
      birthdayLabel: '${rec.month} 月 ${rec.day} 日',
      month: rec.month,
      day: rec.day,
      source: rec.source,
    );
  }
}
