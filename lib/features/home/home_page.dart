/// 生日簿首页。
///
/// 结构：
///   今日寿星卡片（有寿星时）
///   即将到来（按距生日天数排序的列表）
///   空态（无数据时）
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/theme/app_text_styles.dart';
import '../../domain/models/person.dart';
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
    final asyncPersons = ref.watch(personListWithCountdownProvider);
    final todayAsync = ref.watch(todayPersonsProvider);

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            _buildAppBar(context),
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
      floatingActionButton: FloatingActionButton(
        onPressed: onAddPerson,
        child: const AppIcon(
          AppIcons.plus,
          size: 24,
          color: AppColors.white,
          semanticLabel: '添加人物',
        ),
      ),
    );
  }

  Widget _buildAppBar(BuildContext context) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.only(
          left: AppSpacing.lg,
          right: AppSpacing.lg,
          top: AppSpacing.lg,
          bottom: AppSpacing.md,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text('生日簿', style: AppTextStyles.h1),
            ),
            AppIconButton(
              assetPath: AppIcons.search,
              semanticLabel: '搜索角色',
              onPressed: () {},
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildContent(
    BuildContext context,
    List<PersonWithCountdown> items,
    List<Person> today,
  ) {
    if (items.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: EmptyState(
            iconPath: AppIcons.cake,
            title: '还没有生日记录',
            description: '添加一个喜欢的角色，或记录身边人的生日',
            actionLabel: '添加',
            onAction: onAddPerson,
          ),
        ),
      ];
    }

    return [
      if (today.isNotEmpty)
        SliverToBoxAdapter(
          child: TodayStarCard(
            persons: today,
            onTap: onOpenToday,
          ),
        ),
      SliverToBoxAdapter(
        child: SectionHeader(
          today.isEmpty ? '全部生日' : '即将到来',
        ),
      ),
      SliverList.builder(
        itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];
          return BirthdayTile(
            item: item,
            onTap: () => onOpenPerson?.call(item.person.id),
          );
        },
      ),
      const SliverToBoxAdapter(
        child: SizedBox(height: AppSpacing.huge + AppSpacing.xxl),
      ),
    ];
  }
}
