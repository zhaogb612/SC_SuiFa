/// 生日列表项。
///
/// 展示头像、名称、倒计时与日期。
/// 今天生日的人使用主色强调。
library;

import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/birthday_countdown.dart';
import '../../../shared/widgets/app_icon.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../home_providers.dart';

/// 单个人物的列表项。
class BirthdayTile extends StatelessWidget {
  /// 创建列表项。
  const BirthdayTile({
    required this.item,
    super.key,
    this.onTap,
  });

  /// 人物 + 倒计时。
  final PersonWithCountdown item;

  /// 点击回调。
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final person = item.person;
    final countdown = item.countdown;
    final isToday = countdown.isToday;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: AppSizes.listTileHeight,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Row(
            children: [
              AppAvatar(
                name: person.displayName,
                imagePath: person.avatarPath,
                imageUrl: person.avatarUrl,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (person.isFavorite) ...[
                          AppIcon(
                            AppIcons.heart,
                            size: 12,
                            color: AppColors.primary,
                            semanticLabel: '已收藏',
                          ),
                          const SizedBox(width: AppSpacing.xxs),
                        ],
                        Flexible(
                          child: Text(
                            person.displayName,
                            style: AppTextStyles.bodyStrong,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      '${countdown.headline} · ${person.birthdayLabel}',
                      style: AppTextStyles.caption.copyWith(
                        color: isToday
                            ? AppColors.primary
                            : AppColors.textSecondary,
                        fontWeight:
                            isToday ? FontWeight.w600 : FontWeight.w400,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              _buildTrailing(countdown),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTrailing(BirthdayCountdown countdown) {
    if (countdown.isToday) {
      return Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xxs,
        ),
        decoration: BoxDecoration(
          color: AppColors.primaryLight,
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        child: Text(
          '今天',
          style: AppTextStyles.label.copyWith(color: AppColors.primary),
        ),
      );
    }

    return Text(
      countdown.days.toString(),
      style: AppTextStyles.h3.copyWith(
        color: countdown.isWithinWeek
            ? AppColors.primary
            : AppColors.textSecondary,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}
