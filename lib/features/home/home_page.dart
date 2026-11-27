/// 生日簿首页。
///
/// ═══════════════════════════════════════════════════════════════
///  设计说明
/// ═══════════════════════════════════════════════════════════════
///
/// 旧版：居中标题 + 满屏卡片 + 浮动按钮，典型 AI 堆砌。
///
/// 新版参考 Apple 备忘录 / Notion 的信息架构：
///
/// · **左对齐大标题**，右侧留白——不对称产生呼吸感
/// · **今日寿星**用深墨色块，是全屏唯一的重色锚点
/// · **列表不套卡片**，靠留白与细分隔线组织
/// · **小标题用全大写 + 字距**（OVERLINE 风格），
///   比普通灰色小字精致
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_icon.dart';
import '../../shared/widgets/app_widgets.dart';
import 'home_providers.dart';
import 'widgets/birthday_tile.dart';
import 'widgets/today_star_card.dart';
import 'widgets/removable_birthday_list.dart';
import 'widgets/upcoming_header.dart';

/// 首页。
class HomePage extends ConsumerWidget {
  /// 创建首页。
  const HomePage({
    super.key,
    this.onAddPerson,
    this.onOpenPerson,
    this.onOpenToday,
    this.onRemovePerson,
  });

  /// 点击「添加」。
  final VoidCallback? onAddPerson;

  /// 删除某个人物（滑动列表中触发）。
  final Future<void> Function(int personId)? onRemovePerson;

  /// 点击某个人物。
  final void Function(int personId)? onOpenPerson;

  /// 点击今日寿星卡片。
  final VoidCallback? onOpenToday;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
    final asyncPersons = ref.watch(personListWithCountdownProvider);
    final todayAsync = ref.watch(todayPersonsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            _buildHeader(context, ref),
            ...asyncPersons.when(
              data: (items) => _buildContent(
                context,
                items,
                todayAsync.asData?.value ?? const [],
              ),
              loading: () => const [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: LoadingState(),
                ),
              ],
              error: (e, _) => [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: ErrorState(
                    message: '读取数据失败',
                    onRetry: () => ref.invalidate(personListProvider),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      floatingActionButton: _buildFab(),
    );
  }

  /// 顶部：左对齐大标题 + 右上角操作。
  ///
  /// 不用 AppBar——AppBar 自带的高度与居中标题是「工具感」的来源。
  /// 改成自由布局后，标题可以更大、留白更充裕。
  Widget _buildHeader(BuildContext context, WidgetRef ref) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.xl,
          AppSpacing.lg,
          AppSpacing.md,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '岁笺',
                    style: AppTextStyles.h1,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _todayLabel(),
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
            AppIconButton(
              assetPath: AppIcons.search,
              semanticLabel: '搜索角色',
              onPressed: onAddPerson,
            ),
          ],
        ),
      ),
    );
  }

  /// 「2026 年 11 月 22 日 · 周六」这类日期行。
  static String _todayLabel() {
    const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
    final now = DateTime.now();
    return '${now.year} 年 ${now.month} 月 ${now.day} 日 · 周${weekdays[now.weekday - 1]}';
  }

  List<Widget> _buildContent(
    BuildContext context,
    List<PersonWithCountdown> items,
    List<dynamic> today,
  ) {
    if (items.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: EmptyState(
            iconPath: AppIcons.cake,
            title: '还没有记录',
            description: '添加一个喜欢的角色，或记下身边人的生日',
            actionLabel: '添加第一个',
            onAction: onAddPerson,
          ),
        ),
      ];
    }

    // ═══════════════════════════════════════════════════════════
    //  三段式分组
    // ═══════════════════════════════════════════════════════════
    //
    // 用户要求：
    //   · 「直接显示最近生日、全部生日」
    //   · 「还有个当日生日」
    //   · 「分组标不要那么显眼，别丧失美观」
    //
    // 分成三段，标题一律用最克制的小号灰字：
    //   当日生日   今天（0 天）
    //   最近生日   1–7 天
    //   全部生日   8 天以上
    //
    // 标题组件见 widgets/upcoming_header.dart——
    // 上一版用了竖条+色标+横线，视觉噪音太大，已全部去掉。
    final todayList = <PersonWithCountdown>[];
    final upcoming = <PersonWithCountdown>[];
    final later = <PersonWithCountdown>[];

    for (final item in items) {
      final d = item.countdown.days;
      if (d == 0) {
        todayList.add(item);
      } else if (d >= 1 && d <= 7) {
        upcoming.add(item);
      } else {
        later.add(item);
      }
    }

    return [
      // ── 当日生日 ───────────────────────────────────────────
      //
      // 用户要求：「当前生日要独立出一个列表，让用户执行删除等操作」。
      //
      // 结构：
      //   1. 概览卡片（柔和色，不刺眼）
      //   2. 独立列表，每行可滑动删除 / 点击进详情
      //
      // 为什么卡片和列表都要：
      // 卡片给「今天有谁」的全局印象，列表给「逐个处理」的入口。
      // 只有卡片时用户没法单独删除某个人。
      if (todayList.isNotEmpty || today.isNotEmpty) ...[
        SliverToBoxAdapter(
          child: SectionHeader(
            '当日生日',
            trailing: Text(
              '${todayList.isNotEmpty ? todayList.length : today.length} 位',
              style: HomeSectionStyle.normal,
            ),
          ),
        ),
        // 概览卡片
        if (today.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.xxs,
                AppSpacing.lg,
                AppSpacing.xs,
              ),
              child: TodayStarCard(
                persons: today.cast(),
                onTap: onOpenToday,
              ),
            ),
          ),
                // 独立列表（可滑动删除）
        //
        // 用专门的组件而不是内联 Dismissible：
        // 它内部会先本地移除再删数据库，
        // 避免「删了但卡片还在」和 Dismissible 红屏。
        SliverToBoxAdapter(
          child: RemovableBirthdayList(
            items: todayList,
            onOpen: onOpenPerson,
            onRemove: onRemovePerson,
          ),
        ),
      ],

      // ── 最近生日（7 天内）──────────────────────────────────
      if (upcoming.isNotEmpty) ...[
        SliverToBoxAdapter(
          child: SectionHeader(
            '最近生日',
            trailing: Text(
              '${upcoming.length} 位',
              style: HomeSectionStyle.normal,
            ),
          ),
        ),
        SliverList.builder(
          itemCount: upcoming.length,
          itemBuilder: (context, index) {
            final item = upcoming[index];
            return BirthdayTile(
              item: item,
              showDivider: index < upcoming.length - 1,
              onTap: () => onOpenPerson?.call(item.person.id),
            );
          },
        ),
      ],

      // ── 全部生日 ───────────────────────────────────────────
      if (later.isNotEmpty) ...[
        SliverToBoxAdapter(
          child: SectionHeader(
            '全部生日',
            trailing: Text(
              '${later.length} 位',
              style: HomeSectionStyle.normal,
            ),
          ),
        ),
        SliverList.builder(
          itemCount: later.length,
          itemBuilder: (context, index) {
            final item = later[index];
            return BirthdayTile(
              item: item,
              showDivider: index < later.length - 1,
              onTap: () => onOpenPerson?.call(item.person.id),
            );
          },
        ),
      ],

      const SliverToBoxAdapter(
        child: SizedBox(height: AppSpacing.huge + AppSpacing.xxl),
      ),
    ];
  }


  /// 添加按钮。
  ///
  /// 用方形圆角而非正圆——正圆 FAB 是最常见的俗套。
  Widget _buildFab() {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Material(
        color: AppColors.accent,
        borderRadius: BorderRadius.circular(AppRadius.md),
        elevation: 0,
        child: InkWell(
          onTap: onAddPerson,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: SizedBox(
            width: 52,
            height: 52,
            child: Center(
              child: AppIcon(
                AppIcons.plus,
                size: 22,
                color: AppColors.onAccent,
                semanticLabel: '添加人物',
              ),
            ),
          ),
        ),
      ),
    );
  }
}
