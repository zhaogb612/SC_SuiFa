/// 数据统计页。
///
/// ═══════════════════════════════════════════════════════════════
///  设计
/// ═══════════════════════════════════════════════════════════════
///
/// 参考 iOS「屏幕使用时间」、Keep 数据页、读音 App 年度报告的共同做法：
///
/// · **大数字先行**——最重要的数字用最大字号，一眼能读出
/// · **分组卡片**——每张卡只讲一件事，不堆砌
/// · **轻量图表**——月份分布用条形，不用饼图（饼图难比较）
/// · **解释性小字**——大数字下面一行灰字说明它是什么
///
/// 不做花哨的动画和渐变，数据本身就该是主角。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/theme/app_text_styles.dart';
import '../../data/services/stats_service.dart';
import '../../domain/models/diary_entry.dart';
import '../../domain/models/memo.dart';
import '../../domain/models/person.dart';
import '../../shared/widgets/app_icon.dart';
import '../../shared/widgets/app_widgets.dart';
import 'stats_detail_page.dart';
import '../diary/diary_providers.dart';
import '../home/home_providers.dart';
import '../memo/memo_providers.dart';

/// 统计页。
class StatsPage extends ConsumerWidget {
  /// 创建页面。
  const StatsPage({
    super.key,
    this.onOpenPerson,
    this.onRemovePerson,
  });

  /// 点击人物（从钻取列表进入详情）。
  final void Function(int personId)? onOpenPerson;

  /// 删除人物（从钻取列表左滑）。
  final Future<void> Function(int personId)? onRemovePerson;

  /// 打开钻取页。
  void _drill(
    BuildContext context, {
    required String title,
    StatsDrillKind? kind,
    int? month,
    String? zodiac,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StatsDetailPage(
          title: title,
          kind: kind,
          month: month,
          zodiac: zodiac,
          onOpenPerson: onOpenPerson,
          onRemovePerson: onRemovePerson,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppColors.watch(context);

    // 三个数据源
    final persons = ref.watch(personListProvider).asData?.value ??
        const <Person>[];
    final diaries = ref.watch(diaryListProvider).asData?.value ??
        const <DiaryEntry>[];
    final memos =
        ref.watch(memoListProvider).asData?.value ?? const <Memo>[];

    const service = StatsService();
    final bStats = service.computeBirthday(persons);
    final dStats = service.computeDiary(diaries);
    final mStats = service.computeMemo(memos);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            // 头部
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.xl,
                  AppSpacing.lg,
                  AppSpacing.md,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('统计', style: AppTextStyles.h1),
                    const SizedBox(height: 2),
                    Text(
                      '你的记录概览',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // ── 总览 ──────────────────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                ),
                child: _OverviewCard(
                  persons: bStats.total,
                  diaries: dStats.total,
                  memos: mStats.total,
                ),
              ),
            ),

            // ── 生日 ──────────────────────────────────────────
            if (!bStats.isEmpty) ...[
              const SliverToBoxAdapter(
                child: _SectionTitle('生日簿'),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  child: _BirthdayCard(
                    stats: bStats,
                    onDrill: ({
                      required String title,
                      StatsDrillKind? kind,
                      int? month,
                      String? zodiac,
                    }) =>
                        _drill(
                      context,
                      title: title,
                      kind: kind,
                      month: month,
                      zodiac: zodiac,
                    ),
                  ),
                ),
              ),
            ],

            // ── 日记 ──────────────────────────────────────────
            if (!dStats.isEmpty) ...[
              const SliverToBoxAdapter(
                child: _SectionTitle('日记'),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  child: _DiaryCard(stats: dStats),
                ),
              ),
            ],

            // ── 备忘录 ────────────────────────────────────────
            if (!mStats.isEmpty) ...[
              const SliverToBoxAdapter(
                child: _SectionTitle('备忘录'),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  child: _MemoCard(stats: mStats),
                ),
              ),
            ],

            // 空状态
            if (bStats.isEmpty && dStats.isEmpty && mStats.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(
                  iconPath: AppIcons.notebook,
                  title: '还没有可统计的数据',
                  description: '添加几个人物或写几篇日记，这里就会出现分析',
                ),
              ),

            const SliverToBoxAdapter(
              child: SizedBox(height: AppSpacing.huge),
            ),
          ],
        ),
      ),
    );
  }
}

/// 分组标题。
class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.lg,
        AppSpacing.xs,
      ),
      child: Text(
        title,
        style: AppTextStyles.label.copyWith(
          color: AppColors.textTertiary,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

/// 顶部总览：三个大数字。
class _OverviewCard extends StatelessWidget {
  const _OverviewCard({
    required this.persons,
    required this.diaries,
    required this.memos,
  });

  final int persons;
  final int diaries;
  final int memos;

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.lg,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        children: [
          Expanded(child: _bigNumber('$persons', '生日记录')),
          Container(width: 0.5, height: 32, color: AppColors.hairline),
          Expanded(child: _bigNumber('$diaries', '篇日记')),
          Container(width: 0.5, height: 32, color: AppColors.hairline),
          Expanded(child: _bigNumber('$memos', '条备忘')),
        ],
      ),
    );
  }

  Widget _bigNumber(String value, String label) {
    return Column(
      children: [
        Text(
          value,
          style: AppTextStyles.display.copyWith(
            fontSize: 28,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: AppTextStyles.label.copyWith(
            color: AppColors.textTertiary,
          ),
        ),
      ],
    );
  }
}

/// 生日统计卡。
class _BirthdayCard extends StatelessWidget {
  const _BirthdayCard({
    required this.stats,
    required this.onDrill,
  });

  final BirthdayStats stats;

  /// 钻取回调：(标题, 类型, 月份, 星座)。
  final void Function({
    required String title,
    StatsDrillKind? kind,
    int? month,
    String? zodiac,
  }) onDrill;

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);

    return _Card(
      children: [
        // 类型构成
        Row(
          children: [
            Expanded(
              child: _metric(
                '${stats.animeCount}',
                '动漫角色',
                AppColors.primary,
              ),
            ),
            Expanded(
              child: _metric(
                '${stats.realCount}',
                '身边的人',
                AppColors.textPrimary,
              ),
            ),
            Expanded(
              child: _metric(
                '${stats.withAvatar}',
                '有头像',
                AppColors.textPrimary,
              ),
            ),
          ],
        ),

        // 月份分布条形图
        if (stats.byMonth.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          _divider(),
          const SizedBox(height: AppSpacing.md),
          Text(
            '月份分布',
            style: AppTextStyles.label.copyWith(
              color: AppColors.textTertiary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _MonthBars(byMonth: stats.byMonth),
        ],

        // 关键数据
        const SizedBox(height: AppSpacing.md),
        _divider(),
        const SizedBox(height: AppSpacing.md),
        _row('最拥挤的一天',
            stats.mostCrowdedDay.isEmpty
                ? '—'
                : '${stats.mostCrowdedDay}（${stats.mostCrowdedCount} 位）'),
        if (stats.avgAge != null)
          _row('平均年龄', '${stats.avgAge!.toStringAsFixed(1)} 岁'),
        _row('填写年份', '${stats.withYear} 位'),
        _row('不同生日', '${stats.distinctDays} 天'),
        if (stats.favoriteCount > 0)
          _row('收藏', '${stats.favoriteCount} 位'),
      ],
    );
  }
}

/// 月份分布条形图。
///
/// 用横向条形而不是饼图——横向长度更容易比较大小，
/// 尤其在只有 12 个数据点时。
class _MonthBars extends StatelessWidget {
  const _MonthBars({required this.byMonth});

  final List<MonthBucket> byMonth;

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);

    // ⚠️ 必须防御空列表：reduce 在空集合上会抛
    // 「Bad state: No element」，直接红屏。
    // 用户可能在统计页停留时删光所有人物，导致列表瞬间为空。
    if (byMonth.isEmpty) return const SizedBox.shrink();

    var maxCount = 1;
    for (final b in byMonth) {
      if (b.count > maxCount) maxCount = b.count;
    }

    // 补齐 12 个月，缺失的显示空槽
    final counts = List<int>.filled(13, 0);
    for (final b in byMonth) {
      counts[b.month] = b.count;
    }

    return Column(
      children: [
        for (var m = 1; m <= 12; m++)
          if (counts[m] > 0) _bar(m, counts[m], maxCount),
      ],
    );
  }

  Widget _bar(int month, int count, int maxCount) {
    final ratio = maxCount == 0 ? 0.0 : count / maxCount;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            child: Text(
              '$month 月',
              style: AppTextStyles.label.copyWith(
                color: AppColors.textTertiary,
                fontSize: 10,
              ),
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 6,
                backgroundColor: AppColors.surfaceSunken,
                valueColor: AlwaysStoppedAnimation<Color>(
                  AppColors.primary.withValues(alpha: 0.7),
                ),
              ),
            ),
          ),
          SizedBox(
            width: 26,
            child: Text(
              '$count',
              textAlign: TextAlign.right,
              style: AppTextStyles.label.copyWith(
                color: AppColors.textSecondary,
                fontSize: 10,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 日记统计卡。
class _DiaryCard extends StatelessWidget {
  const _DiaryCard({required this.stats});

  final DiaryStats stats;

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);

    return _Card(
      children: [
        Row(
          children: [
            Expanded(
              child: _metric(
                '${stats.thisMonth}',
                '本月',
                AppColors.primary,
              ),
            ),
            Expanded(
              child: _metric('${stats.thisYear}', '今年', AppColors.textPrimary),
            ),
            Expanded(
              child: _metric(
                '${stats.currentStreak}',
                '连续天数',
                stats.currentStreak > 0
                    ? AppColors.primary
                    : AppColors.textPrimary,
              ),
            ),
          ],
        ),

        const SizedBox(height: AppSpacing.lg),
        _divider(),
        const SizedBox(height: AppSpacing.md),

        _row('总字数', _formatNumber(stats.totalChars)),
        _row('平均每篇', '${stats.avgChars} 字'),
        _row('最长一篇', '${stats.longestChars} 字'),
        _row('记录天数', '${stats.activeDays} 天'),
        if (stats.currentStreak > 0)
          _row('当前连续', '${stats.currentStreak} 天'),
        if (stats.longestStreak > 1)
          _row('最长连续', '${stats.longestStreak} 天'),
        if (stats.firstEntry != null)
          _row(
            '第一篇',
            '${stats.firstEntry!.year} 年 ${stats.firstEntry!.month} 月 '
                '${stats.firstEntry!.day} 日',
          ),

        // 心情分布
        if (stats.moodCounts.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          _divider(),
          const SizedBox(height: AppSpacing.md),
          Text(
            '心情分布',
            style: AppTextStyles.label.copyWith(
              color: AppColors.textTertiary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              for (final e in stats.moodCounts.entries)
                _moodChip(e.key.label, e.value),
            ],
          ),
        ],
      ],
    );
  }

  Widget _moodChip(String label, int count) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.surfaceSunken,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        '$label $count',
        style: AppTextStyles.label.copyWith(
          color: AppColors.textSecondary,
          fontSize: 10,
        ),
      ),
    );
  }
}

/// 备忘录统计卡。
class _MemoCard extends StatelessWidget {
  const _MemoCard({required this.stats});

  final MemoStats stats;

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);

    final percent = (stats.doneRate * 100).round();

    return _Card(
      children: [
        Row(
          children: [
            Expanded(
              child: _metric(
                '$percent%',
                '完成率',
                AppColors.primary,
              ),
            ),
            Expanded(
              child: _metric(
                '${stats.pending}',
                '待办',
                AppColors.textPrimary,
              ),
            ),
            Expanded(
              child: _metric(
                '${stats.doneThisWeek}',
                '本周完成',
                AppColors.textPrimary,
              ),
            ),
          ],
        ),

        const SizedBox(height: AppSpacing.lg),
        _divider(),
        const SizedBox(height: AppSpacing.md),

        _row('总数', '${stats.total} 条'),
        _row('已完成', '${stats.done} 条'),
        if (stats.overdue > 0)
          _row(
            '已过期',
            '${stats.overdue} 条',
            color: AppColors.danger,
          ),
        if (stats.withReminder > 0)
          _row('设了提醒', '${stats.withReminder} 条'),
        if (stats.pinned > 0) _row('置顶', '${stats.pinned} 条'),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════
//  共用小组件
// ═══════════════════════════════════════════════════════════════

/// 卡片外壳。
class _Card extends StatelessWidget {
  const _Card({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }
}

/// 大数字 + 标签。
Widget _metric(String value, String label, Color color) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        value,
        style: AppTextStyles.display.copyWith(
          fontSize: 22,
          color: color,
        ),
      ),
      const SizedBox(height: 1),
      Text(
        label,
        style: AppTextStyles.label.copyWith(
          color: AppColors.textTertiary,
          fontSize: 10,
        ),
      ),
    ],
  );
}

/// 一行「标签 —— 值」。
Widget _row(String label, String value, {Color? color}) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: AppTextStyles.caption.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ),
        Text(
          value,
          style: AppTextStyles.caption.copyWith(
            color: color ?? AppColors.textPrimary,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    ),
  );
}

Widget _divider() => Container(height: 0.5, color: AppColors.hairline);

String _formatNumber(int n) {
  if (n < 10000) return '$n';
  final w = n / 10000;
  return '${w.toStringAsFixed(1)} 万';
}
