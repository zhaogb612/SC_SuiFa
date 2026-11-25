/// 生日簿功能的 Provider。
///
/// 这些 Provider 把 Repository 的数据暴露给 UI，
/// 并在数据变化时自动触发重建。
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/utils/birthday_calculator.dart';
import '../../data/services/character_dataset.dart';
import '../../data/services/remote_character_service.dart';
import '../../domain/models/birthday_countdown.dart';
import '../../data/repositories/character_cache_repository.dart';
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
/// 某人的提醒规则（响应式）。
///
/// ⚠️ 曾经用 FutureProvider —— 只在首次读取时查询一次。
/// 结果：改完提醒时间返回详情页，看到的仍是旧数据，
/// 必须杀掉应用重进才更新。
///
/// 改用 StreamProvider 后，数据库一变 UI 自动刷新。
/// 这是「改完立刻生效」的关键。
final personRulesProvider =
    StreamProvider.family<List<ReminderRule>, int>((ref, personId) {
  final repo = ref.watch(personRepositoryProvider);
  return repo.watchRules(personId);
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
/// 2. 本地结果不足 20 条时，**同时**发起线上查询并合并
/// 3. 线上结果同样做相关性过滤，避免返回无关热门角色
///
/// 返回的是本地 + 线上合并去重后的结果。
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

  // ── 本地搜索 ────────────────────────────────────────────────
  final localHits = dataset
      .search(trimmed, limit: 30)
      .map(CharacterRecordView.fromRecord)
      .toList();

  // ═══════════════════════════════════════════════════════════
  //  ！关键修复！
  // ═══════════════════════════════════════════════════════════
  //
  // 旧逻辑：本地有结果就 return，**不查线上**。
  // 这导致「双重模式」实际退化成「只剩本地」——
  // 用户搜「雷姆」时，本地模糊命中几条无关记录就直接返回，
  // 线上真正的雷姆根本不会出现。
  //
  // 新逻辑：本地与线上**并行**，合并展示。本地优先排序，
  // 线上结果补充在后（去重）。
  //
  // 只有本地结果达到一定数量时才跳过线上，避免无谓请求——
  // 但这个阈值设得很高（20 条），因为本地数据集只有 669 条，
  // 能命中 20 条以上说明查询确实很宽泛。
  final remote = ref.watch(remoteCharacterServiceProvider);
  final cache = ref.watch(characterCacheProvider);

  RemoteSearchResult? remoteResult;
  String? remoteError;

  final needRemote = localHits.length < 20;

  if (needRemote) {
    try {
      remoteResult = await remote.search(trimmed, localDataset: dataset);
      remoteError = remoteResult.error;
    } catch (e) {
      remoteError = '线上搜索失败：$e';
    }
  }

  // ═══════════════════════════════════════════════════════════
  //  先用缓存填一遍，命中缓存的条目立刻有头像和生日
  // ═══════════════════════════════════════════════════════════
  //
  // 用户反馈：「每次打开都一条条加载，应该做本地缓存」。
  //
  // 这里在补齐网络请求之前先查本地缓存：
  // · 命中 → 直接用缓存的头像和生日，UI 立刻完整
  // · 未命中 → 保持占位，下面再走网络补齐
  //
  // 效果：同一个角色第二次搜到就是瞬间完整显示。
  Map<String, CharacterRecord> cachedMap = const {};
  if (cache != null && remoteResult != null && remoteResult.records.isNotEmpty) {
    cachedMap = await cache.getMany(
      remoteResult.records.map((r) => r.id).toList(),
    );
  }

  // ── 合并去重 ────────────────────────────────────────────────
  // 依据「显示名 + 月 + 日」判重，避免同名同生日的重复条目
  final seen = <String>{
    for (final h in localHits) '${h.name}|${h.month}|${h.day}',
  };

  final merged = <CharacterRecordView>[...localHits];

  if (remoteResult != null) {
    for (final rec in remoteResult.records) {
      // 缓存优先：命中则直接用缓存里的头像和生日，
      // 列表一出现就是完整的，不用等网络
      final effective = cachedMap[rec.id] ?? rec;
      final view = CharacterRecordView.fromRecord(effective);
      final key = '${view.name}|${view.month}|${view.day}';
      if (seen.contains(key)) continue;
      seen.add(key);
      merged.add(view);
    }
  }

  // ── 补齐剩余未命中缓存的条目 ────────────────────────────────
  //
  // ═══════════════════════════════════════════════════════════
  //  两层策略
  // ═══════════════════════════════════════════════════════════
  //
  // 1. 本地缓存（上面已做）——零延迟
  // 2. 网络补齐（这里）——只处理缓存没有的
  //
  // 这样同一角色第二次搜到就是瞬间完整，
  // 只有真正新的角色才走网络。
  //
  // 网络补齐限 12 条：每条约 600ms，
  // 补太多会拖垮 Bangumi 反代。
  if (remoteResult != null && remoteResult.needsDetail) {
    final stale = merged
        .where((v) =>
            (v.month == 0 || v.avatar == null) &&
            !cachedMap.containsKey(v.id))
        .take(12)
        .toList();

    final fetched = <CharacterRecord>[];

    for (final view in stale) {
      try {
        final detail = await remote.loadDetail(view.id);
        if (detail == null) continue;

        // 即使 detail.month == 0（数据源确实没生日）也要用它的头像，
        // 否则用户看到的永远是灰色占位
        final idx = merged.indexWhere((m) => m.id == view.id);
        if (idx >= 0) {
          merged[idx] = CharacterRecordView.fromRecord(detail);
        }
        fetched.add(detail);
      } catch (e) {
        // 单条失败不影响其他条目
        debugPrint('补齐详情失败 ${view.id}: $e');
      }
    }

    // 批量写回缓存，下次搜同一个词就瞬间完整
    if (cache != null && fetched.isNotEmpty) {
      await cache.putMany(fetched);
    }
  }

  // ── 判定状态 ────────────────────────────────────────────────
  final SearchState state;
  if (merged.isEmpty) {
    state = SearchState.notFound;
  } else if (localHits.isNotEmpty && merged.length > localHits.length) {
    state = SearchState.both;
  } else if (localHits.isNotEmpty) {
    state = SearchState.localOnly;
  } else {
    state = SearchState.remoteOnly;
  }

  return SearchOutcome(
    local: localHits,
    remote: merged.length > localHits.length
        ? merged.sublist(localHits.length)
        : const [],
    merged: merged,
    state: state,
    remoteError: remoteError,
    remoteSource: remoteResult?.source,
    remoteSearched: needRemote,
    remoteNotice: remoteResult?.notice,
  );
});

/// 搜索状态的来源。
enum SearchState {
  /// 未输入。
  idle,

  /// 只命中本地。
  localOnly,

  /// 本地与线上都有命中。
  both,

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
    this.remoteSource,
    this.remoteSearched = false,
    this.remoteNotice,
    List<CharacterRecordView>? merged,
  }) : _merged = merged;

  /// 本地命中的角色。
  final List<CharacterRecordView> local;

  /// 线上查到的角色。
  final List<CharacterRecordView> remote;

  /// 结果来源状态。
  final SearchState state;

  /// 线上搜索的错误信息（若有）。
  final String? remoteError;

  /// 线上结果来自哪个源。
  final RemoteSource? remoteSource;

  /// 本次是否真的发起了线上查询。
  final bool remoteSearched;

  /// 线上结果的补充说明（如「角色存在但缺生日」）。
  final String? remoteNotice;

  final List<CharacterRecordView>? _merged;

  /// 全部结果（本地 + 线上，已去重，本地优先）。
  List<CharacterRecordView> get all => _merged ?? [...local, ...remote];

  /// 是否为空。
  bool get isEmpty => all.isEmpty;
}

/// 线上角色搜索服务。
final remoteCharacterServiceProvider =
    Provider<RemoteCharacterService>((ref) {
  return const MultiSourceSearchService();
});

/// 角色缓存仓储。
///
/// 在 main() 中通过 override 注入。
/// 未注入时为 null，搜索退化为「无缓存」但功能正常。
final characterCacheProvider = Provider<CharacterCacheRepository?>((ref) {
  return null;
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
    this.nameCn,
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

  /// 简体中文名（若有）。
  final String? nameCn;

  /// 数据来源标识（`bgm` / `anilist`）。
  final String? source;

  /// 从数据集记录构造。
  factory CharacterRecordView.fromRecord(CharacterRecord rec) {
    return CharacterRecordView(
      id: rec.id,
      // 显示名优先用中文名——中文用户需要看到「雷姆」而不是「Rem」
      name: rec.nameCn?.isNotEmpty == true ? rec.nameCn! : rec.name,
      originalName: rec.nameOriginal,
      aliases: rec.aliases,
      avatar: rec.avatar,
      birthdayLabel: '${rec.month} 月 ${rec.day} 日',
      month: rec.month,
      day: rec.day,
      nameCn: rec.nameCn,
      source: rec.source,
    );
  }
}
