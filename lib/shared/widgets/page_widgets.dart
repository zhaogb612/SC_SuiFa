/// 共享的页面组件。
///
/// ═══════════════════════════════════════════════════════════════
///  为什么集中到这里
/// ═══════════════════════════════════════════════════════════════
///
/// 之前每个页面各写一遍大标题、FAB、空状态，
/// 导致细节不一致：有的标题上边距 xl、有的 lg，
/// FAB 有的用正圆、有的用圆角，空状态文案风格也不统一。
///
/// 抽成共享组件后，改一处就全局生效，
/// 视觉自然统一。这也是设计系统该有的样子。
library;

import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/theme/app_text_styles.dart';
import 'app_icon.dart';

/// 页面大标题区。
///
/// 左对齐的大标题 + 可选的副标题与计数，
/// 与全站「排版优于装饰」的原则一致。
class PageHeader extends StatelessWidget {
  /// 创建标题区。
  const PageHeader({
    required this.title,
    super.key,
    this.subtitle,
    this.count,
    this.actions = const [],
    this.padding,
  });

  /// 主标题。
  final String title;

  /// 副标题（如日期）。
  final String? subtitle;

  /// 右侧计数（如「12 篇」）。
  final String? count;

  /// 右侧操作按钮。
  final List<Widget> actions;

  /// 自定义内边距。
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding ??
          const EdgeInsets.fromLTRB(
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
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        style: AppTextStyles.h1,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (count != null) ...[
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        count!,
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.textTertiary,
                        ),
                      ),
                    ],
                  ],
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.textTertiary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

/// 统一的浮动按钮。
///
/// 方形圆角而非正圆——正圆 FAB 是最没有设计感的选择，
/// 而且在深色模式下容易变成白底白字（用 accent 而非 ink 解决）。
class AppFab extends StatelessWidget {
  /// 创建按钮。
  const AppFab({
    required this.onTap,
    super.key,
    this.icon = AppIcons.plus,
    this.semanticLabel,
    this.key2,
  });

  /// 点击回调。
  final VoidCallback onTap;

  /// 图标。
  final String icon;

  /// 无障碍标签。
  final String? semanticLabel;

  /// 供聚光灯引导定位的 key。
  final GlobalKey? key2;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Material(
        key: key2,
        color: AppColors.accent,
        borderRadius: BorderRadius.circular(AppRadius.md),
        elevation: 0,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: SizedBox(
            width: 52,
            height: 52,
            child: Center(
              child: AppIcon(
                icon,
                size: 22,
                color: AppColors.onAccent,
                semanticLabel: semanticLabel,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 统一下拉筛选条。
class FilterBar extends StatelessWidget {
  /// 创建筛选条。
  const FilterBar({
    required this.labels,
    required this.selectedIndex,
    required this.onSelect,
    super.key,
  });

  /// 选项文字。
  final List<String> labels;

  /// 当前选中索引。
  final int selectedIndex;

  /// 选择回调。
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        itemCount: labels.length,
        itemBuilder: (context, i) {
          final selected = i == selectedIndex;
          return Padding(
            padding: const EdgeInsets.only(right: AppSpacing.xs),
            child: Material(
              color: selected
                  ? AppColors.primarySoft
                  : AppColors.surfaceSunken,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: InkWell(
                onTap: () => onSelect(i),
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 7,
                  ),
                  child: Text(
                    labels[i],
                    style: AppTextStyles.caption.copyWith(
                      color: selected
                          ? AppColors.primary
                          : AppColors.textSecondary,
                      fontWeight:
                          selected ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// 分组小标题（overline 风格）。
class GroupLabel extends StatelessWidget {
  /// 创建分组标题。
  const GroupLabel({
    required this.label,
    super.key,
    this.count,
    this.dimmed = false,
  });

  /// 标题文字。
  final String label;

  /// 右侧计数。
  final String? count;

  /// 是否弱化（用于「已过」这类分组）。
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.xs,
      ),
      child: Row(
        children: [
          Text(
            label,
            style: AppTextStyles.overline.copyWith(
              color: dimmed
                  ? AppColors.textDisabled
                  : AppColors.textTertiary,
            ),
          ),
          if (count != null) ...[
            const SizedBox(width: AppSpacing.xs),
            Text(
              count!,
              style: AppTextStyles.label.copyWith(
                color: AppColors.textDisabled,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
