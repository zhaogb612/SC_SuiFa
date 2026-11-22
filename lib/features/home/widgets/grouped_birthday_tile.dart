/// 分组后的生日列表项。
///
/// 相比旧版多了两件事：
/// 1. **年龄显示**（有出生年份时）
/// 2. **已过状态**的灰化与文案
library;

import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/app_icon.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../birthday_grouper.dart';

/// 分组生日列表项。
class GroupedBirthdayTile extends StatelessWidget {
  /// 创建列表项。
  const GroupedBirthdayTile({
    required this.item,
    super.key,
    this.onTap,
    this.showDivider = true,
  });

  /// 展示数据。
  final PersonGroupItem item;

  /// 点击回调。
  final VoidCallback? onTap;

  /// 是否显示分隔线。
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final person = item.person;
    final isToday = item.isToday;
    final isPassed = item.isPassed;

    return Material(
      color: palette.transparentOrBlack,
      child: InkWell(
        onTap: onTap,
        splashColor: palette.primarySoft,
        highlightColor: palette.primarySoft.withValues(alpha: 0.5),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.md,
              ),
              child: Row(
                children: [
                  _buildLeading(palette, isToday, isPassed),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(child: _buildInfo(palette, isPassed)),
                  const SizedBox(width: AppSpacing.md),
                  _buildTrailing(palette, isPassed),
                ],
              ),
            ),
            if (showDivider)
              Padding(
                padding: const EdgeInsets.only(left: AppSpacing.lg + 36),
                child: Container(height: 1, color: palette.hairline),
              ),
          ],
        ),
      ),
    );
  }

  /// 左侧：今天用色条，已过用灰化头像。
  Widget _buildLeading(AppPalette palette, bool isToday, bool isPassed) {
    if (isToday) {
      return SizedBox(
        width: 28,
        height: 28,
        child: Center(
          child: Container(
            width: 3,
            height: 20,
            decoration: BoxDecoration(
              color: palette.primary,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
      );
    }

    return Opacity(
      opacity: isPassed ? 0.45 : 1.0,
      child: AppAvatar(
        name: item.person.displayName,
        size: 28,
        imagePath: item.person.avatarPath,
        imageUrl: item.person.avatarUrl,
      ),
    );
  }

  /// 中间：名称 + 生日日期 + 年龄。
  Widget _buildInfo(AppPalette palette, bool isPassed) {
    final person = item.person;
    final textColor =
        isPassed ? palette.textDisabled : palette.textPrimary;

    // 生日行：带年份的完整日期 + 年龄
    //
    // 之前只显示「3 月 24 日 · 将满 28 岁」，
    // 用户看不到出生年份本身，没法直观知道是哪一年生的。
    // 现在有年份时直接显示「1998 年 3 月 24 日 · 将满 28 岁」。
    final parts = <String>[];

    if (person.birthYear != null) {
      parts.add('${person.birthYear} 年 ${person.birthdayLabel}');
      final age = isPassed ? item.ageAtLast : item.ageAtNext;
      if (age != null && age >= 0) {
        parts.add(isPassed ? '$age 岁' : '将满 $age 岁');
      }
    } else {
      // 无年份（动漫角色常见）：只显示月日 + 星座
      parts.add(person.birthdayLabel);
      parts.add(_zodiacOf(person.birthMonth, person.birthDay));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          children: [
            if (person.isFavorite) ...[
              AppIcon(
                AppIcons.heart,
                size: 11,
                color: isPassed ? palette.textDisabled : palette.primary,
                semanticLabel: '已收藏',
              ),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                person.displayName,
                style: AppTextStyles.bodyStrong.copyWith(
                  color: item.isToday && !isPassed
                      ? palette.primary
                      : textColor,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          parts.join(' · '),
          style: AppTextStyles.numberSmall.copyWith(
            color: isPassed ? palette.textDisabled : palette.textTertiary,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  /// 右侧：天数 / 今天 / 已过。
  Widget _buildTrailing(AppPalette palette, bool isPassed) {
    if (item.isToday) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: palette.primary,
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        child: Text(
          '今天',
          style: AppTextStyles.label.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    }

    if (isPassed) {
      // 已过：显示「已过 N 天」，灰化
      return Text(
        '已过 ${item.daysSince} 天',
        style: AppTextStyles.numberSmall.copyWith(
          color: palette.textDisabled,
        ),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${item.daysUntil}',
          style: AppTextStyles.number.copyWith(
            color: item.daysUntil <= 7 ? palette.primary : palette.ink,
          ),
        ),
        const SizedBox(width: 2),
        Text(
          '天',
          style: AppTextStyles.label.copyWith(
            color: palette.textTertiary,
            letterSpacing: 0,
          ),
        ),
      ],
    );
  }

  static String _zodiacOf(int month, int day) {
    // 复用计算器
    return _zodiac(month, day);
  }

  static String _zodiac(int month, int day) {
    const boundaries = <int, int>{
      1: 20, 2: 19, 3: 21, 4: 20, 5: 21, 6: 22,
      7: 23, 8: 23, 9: 23, 10: 24, 11: 23, 12: 22,
    };
    const signs = <int, String>{
      1: '水瓶座', 2: '双鱼座', 3: '白羊座', 4: '金牛座',
      5: '双子座', 6: '巨蟹座', 7: '狮子座', 8: '处女座',
      9: '天秤座', 10: '天蝎座', 11: '射手座', 12: '摩羯座',
    };
    if (day >= boundaries[month]!) return signs[month]!;
    final prev = month == 1 ? 12 : month - 1;
    return signs[prev]!;
  }
}

extension on AppPalette {
  Color get transparentOrBlack => const Color(0x00000000);
}
