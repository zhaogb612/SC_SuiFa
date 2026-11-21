/// 今日寿星卡片。
///
/// 首页的视觉焦点，使用品牌渐变背景。
/// 设计规范：渐变**仅**用于此卡片与倒计时进度环。
library;

import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/person.dart';
import '../../../shared/widgets/app_icon.dart';

/// 今日寿星卡片。
///
/// [persons] 为空时由调用方决定是否渲染（通常不渲染）。
class TodayStarCard extends StatelessWidget {
  /// 创建卡片。
  const TodayStarCard({
    required this.persons,
    super.key,
    this.onTap,
  });

  /// 今天生日的人（可能多个）。
  final List<Person> persons;

  /// 点击回调。
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    if (persons.isEmpty) return const SizedBox.shrink();

    final primary = persons.first;
    final isMultiple = persons.length > 1;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Material(
        color: AppColors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.xl),
          child: Ink(
            decoration: BoxDecoration(
              gradient: kBrandGradient,
              borderRadius: BorderRadius.circular(AppRadius.xl),
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      AppIcon(
                        AppIcons.cake,
                        size: 16,
                        color: AppColors.onPrimarySecondary,
                        semanticLabel: '生日',
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        isMultiple ? '今天有 ${persons.length} 位寿星' : '今天',
                        style: AppTextStyles.label.copyWith(
                          color: AppColors.onPrimarySecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    '${primary.displayName} 的生日',
                    style: AppTextStyles.h1.copyWith(color: AppColors.onPrimary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (primary.originalName != null) ...[
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      primary.originalName!,
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.onPrimaryMuted,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  if (isMultiple) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      persons.skip(1).map((p) => p.displayName).join('、'),
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.onPrimaryMuted,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.xs,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.onPrimaryFill,
                          borderRadius:
                              BorderRadius.circular(AppRadius.full),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              primary.birthdayLabel,
                              style: AppTextStyles.label.copyWith(
                                color: AppColors.onPrimary,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            AppIcon(
                              AppIcons.chevronRight,
                              size: 12,
                              color: AppColors.onPrimary,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
