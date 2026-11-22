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

/// 首页。
class HomePage extends ConsumerWidget {
  /// 创建首页。
  const HomePage({
    super.key,
    this.onAddPerson,
    this.onOpenPerson,
    this.onOpenToday,
  });

  /// 点击「添加」。
  final VoidCallback? onAddPerson;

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

    return [
      if (today.isNotEmpty) ...[
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: TodayStarCard(
              persons: today.cast(),
              onTap: onOpenToday,
            ),
          ),
        ),
      ],
      SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            today.isEmpty ? AppSpacing.lg : AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: Text(
            today.isEmpty ? '全部' : '即将到来',
            style: AppTextStyles.overline,
          ),
        ),
      ),
      SliverList.builder(
        itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];
          return BirthdayTile(
            item: item,
            showDivider: index < items.length - 1,
            onTap: () => onOpenPerson?.call(item.person.id),
          );
        },
      ),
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
