/// 今日寿星卡片。
///
/// ═══════════════════════════════════════════════════════════════
///  设计说明
/// ═══════════════════════════════════════════════════════════════
///
/// 这是全屏**唯一的重色块**。整页其他部分都是浅色留白，
/// 只有这里用深墨色，形成绝对视觉焦点——这是大厂设计的常用手法。
///
/// 不用蓝色渐变：蓝色渐变已经被用滥了，且与浅色页面撞色。
/// 深墨蓝（#0F1A2E）与浅背景形成强对比，更沉稳。
library;

import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/person.dart';
import '../../../shared/widgets/app_icon.dart';
import '../../../shared/widgets/app_widgets.dart';

/// 今日寿星卡片。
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
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
    if (persons.isEmpty) return const SizedBox.shrink();

    final primary = persons.first;
    final isMultiple = persons.length > 1;

    return Material(
      color: AppColors.ink,
      borderRadius: BorderRadius.circular(AppRadius.xl),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        splashColor: AppColors.onInkMuted.withValues(alpha: 0.1),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 顶部：小标签
              Row(
                children: [
                  Text(
                    '今天',
                    style: AppTextStyles.overline.copyWith(
                      color: AppColors.onInkMuted,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Container(
                    width: 16,
                    height: 1,
                    color: AppColors.onInkMuted,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),

              // 主信息：头像 + 名字
              Row(
                children: [
                  if (!isMultiple)
                    AppAvatar(
                      name: primary.displayName,
                      size: 44,
                      imagePath: primary.avatarPath,
                      imageUrl: primary.avatarUrl,
                    ),
                  if (!isMultiple) const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isMultiple
                              ? '${persons.length} 位寿星'
                              : primary.displayName,
                          style: AppTextStyles.h2.copyWith(
                            color: AppColors.onInk,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (!isMultiple && primary.originalName != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            primary.originalName!,
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.onInkMuted,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                        if (isMultiple) ...[
                          const SizedBox(height: 2),
                          Text(
                            persons
                                .map((p) => p.displayName)
                                .join('、'),
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.onInkMuted,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),

              // 底部：日期 + 箭头
              Row(
                children: [
                  Text(
                    primary.birthdayLabel,
                    style: AppTextStyles.numberSmall.copyWith(
                      color: AppColors.onInkSecondary,
                    ),
                  ),
                  const Spacer(),
                  AppIcon(
                    AppIcons.chevronRight,
                    size: 16,
                    color: AppColors.onInkMuted,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
