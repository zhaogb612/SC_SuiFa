/// 统计详情页：可点击进入的明细列表。
///
/// ═══════════════════════════════════════════════════════════════
///  为什么需要
/// ═══════════════════════════════════════════════════════════════
///
/// 用户反馈：「统计页只有数字，无法点进去看明细，也不能删除」。
///
/// 统计页上的「8 个动漫角色」只是个数字。用户想知道是哪 8 个、
/// 想删掉其中一个、想点进去看详情——这些都做不到。
///
/// 这个页面承接三种钻取：
///   · 按类型（动漫角色 / 身边的人 / 收藏 / 有头像）
///   · 按月份（某月有谁）
///   · 按星座（某个星座有谁）
///
/// 列表项复用 RemovableBirthdayList，行为与首页一致：
/// 左滑删除、点击进详情、删除前确认。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/birthday_calculator.dart';
import '../../data/services/stats_service.dart';
import '../../domain/models/birthday_countdown.dart';
import '../../domain/models/person.dart';
import '../../shared/widgets/app_icon.dart';
import '../../shared/widgets/app_widgets.dart';
import '../home/home_providers.dart';
import '../home/widgets/removable_birthday_list.dart';

/// 钻取的类型。
enum StatsDrillKind {
  /// 全部生日记录。
  all,

  /// 仅动漫角色。
  anime,

  /// 仅身边的人。
  real,

  /// 收藏的。
  favorite,

  /// 有头像的。
  withAvatar,
}

/// 统计详情页。
class StatsDetailPage extends ConsumerWidget {
  /// 创建页面。
  const StatsDetailPage({
    required this.title,
    super.key,
    this.kind,
    this.month,
    this.zodiac,
    this.onOpenPerson,
    this.onRemovePerson,
  });

  /// 页面标题。
  final String title;

  /// 按类型筛选。
  final StatsDrillKind? kind;

  /// 按月份筛选（1–12）。
  final int? month;

  /// 按星座筛选。
  final String? zodiac;

  /// 点击人物。
  final void Function(int personId)? onOpenPerson;

  /// 删除人物。
  final Future<void> Function(int personId)? onRemovePerson;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppColors.watch(context);

    final asyncPersons = ref.watch(personListProvider);
    final all = asyncPersons.asData?.value ?? const <Person>[];

    // 按条件筛选
    var filtered = all;
    if (kind != null) {
      switch (kind!) {
        case StatsDrillKind.all:
          break;
        case StatsDrillKind.anime:
          filtered = filtered
              .where((p) => p.kind == PersonKind.anime)
              .toList();
        case StatsDrillKind.real:
          filtered =
              filtered.where((p) => p.kind == PersonKind.real).toList();
        case StatsDrillKind.favorite:
          filtered = filtered.where((p) => p.isFavorite).toList();
        case StatsDrillKind.withAvatar:
          filtered = filtered
              .where((p) =>
                  (p.avatarPath?.isNotEmpty ?? false) ||
                  (p.avatarUrl?.isNotEmpty ?? false))
              .toList();
      }
    }
    if (month != null) {
      filtered = filtered.where((p) => p.birthMonth == month).toList();
    }
    if (zodiac != null) {
      filtered = filtered
          .where((p) => StatsService.zodiacOf(p.birthMonth, p.birthDay) == zodiac)
          .toList();
    }

    // 转成带倒计时的视图，按距下次生日排序
    final now = DateTime.now();
    final items = filtered.map((p) {
      final days = BirthdayCalculator.daysUntil(
        month: p.birthMonth,
        day: p.birthDay,
        now: now,
      );
      return PersonWithCountdown(
        person: p,
        countdown: BirthdayCountdown.fromDays(days),
      );
    }).toList()
      ..sort((a, b) => a.countdown.days.compareTo(b.countdown.days));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: AppIconButton(
          assetPath: AppIcons.arrowLeft,
          semanticLabel: '返回',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, style: AppTextStyles.bodyStrong),
            Text(
              '${items.length} 位',
              style: AppTextStyles.label.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
          ],
        ),
      ),
      body: items.isEmpty
          ? const EmptyState(
              iconPath: AppIcons.cake,
              title: '这里还没有人',
              description: '换个条件看看，或者去首页添加',
            )
          : ListView(
              padding: const EdgeInsets.only(
                top: AppSpacing.sm,
                bottom: AppSpacing.huge,
              ),
              children: [
                RemovableBirthdayList(
                  items: items,
                  onOpen: onOpenPerson,
                  onRemove: onRemovePerson,
                ),
              ],
            ),
    );
  }
}

/// 统计页可点击的指标块。
///
/// 数字 + 标签 + 右侧箭头，明确告诉用户「这个能点」。
class TappableMetric extends StatelessWidget {
  /// 创建指标块。
  const TappableMetric({
    required this.value,
    required this.label,
    super.key,
    this.color,
    this.onTap,
  });

  /// 数值。
  final String value;

  /// 标签。
  final String label;

  /// 数值颜色。
  final Color? color;

  /// 点击回调。为 null 时不显示箭头且不可点。
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: AppTextStyles.display.copyWith(
            fontSize: 22,
            color: color ?? AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 1),
        Row(
          children: [
            Text(
              label,
              style: AppTextStyles.label.copyWith(
                color: AppColors.textTertiary,
                fontSize: 10,
              ),
            ),
            if (onTap != null) ...[
              const SizedBox(width: 2),
              AppIcon(
                AppIcons.chevronRight,
                size: 9,
                color: AppColors.textDisabled,
                semanticLabel: '查看详情',
              ),
            ],
          ],
        ),
      ],
    );

    if (onTap == null) return content;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: content,
      ),
    );
  }
}
