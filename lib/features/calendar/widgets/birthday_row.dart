/// 日历里的生日行。
///
/// ═══════════════════════════════════════════════════════════════
///  设计参考
/// ═══════════════════════════════════════════════════════════════
///
/// 参考 iOS 通讯录与 Harmony OS 日程列表的做法：
///
/// · 行高统一、留白充足，不用密集列表
/// · 左侧圆形头像，与全站头像体系一致
/// · 主标题（名字）+ 次标题（年龄/距今天数）分层
/// · 右侧箭头提示可点击
/// · 分隔线只在行间，且左侧缩进对齐文字——这是 iOS 的细节
///
/// 为什么不做成卡片：
/// 卡片在滚动列表里会产生大量圆角阴影，视觉噪音大。
/// 大厂列表通常用「扁平 + 分隔线」，扫读效率更高。
library;

import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/person.dart';
import '../../../shared/widgets/app_icon.dart';
import '../../../shared/widgets/app_widgets.dart';

/// 日历中的一行生日。
class BirthdayRow extends StatelessWidget {
  /// 创建行。
  const BirthdayRow({
    required this.person,
    super.key,
    this.onTap,
    this.showDivider = true,
  });

  /// 人物。
  final Person person;

  /// 点击回调。
  final VoidCallback? onTap;

  /// 是否显示底部分隔线。
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    // 订阅主题，否则深浅色切换后不重建
    AppColors.watch(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                children: [
                  // 头像
                  AppAvatar(
                    name: person.displayName,
                    size: 40,
                    imagePath: person.avatarPath,
                    imageUrl: person.avatarUrl,
                  ),
                  const SizedBox(width: AppSpacing.md),

                  // 名字 + 年龄
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          person.displayName,
                          style: AppTextStyles.bodyStrong,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (_subtitle.isNotEmpty) ...[
                          const SizedBox(height: 1),
                          Text(
                            _subtitle,
                            style: AppTextStyles.label.copyWith(
                              color: AppColors.textTertiary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
                  ),

                  // 今天标记
                  if (_isToday) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft,
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Text(
                        '今天',
                        style: AppTextStyles.label.copyWith(
                          color: AppColors.primary,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                  ],

                  // 右侧箭头
                  AppIcon(
                    AppIcons.chevronRight,
                    size: 14,
                    color: AppColors.textDisabled,
                    semanticLabel: '查看详情',
                  ),
                ],
              ),
            ),

            // 分隔线：左侧缩进对齐文字（iOS 风格）
            if (showDivider)
              Padding(
                padding: const EdgeInsets.only(left: 68),
                child: Container(
                  height: 0.5,
                  color: AppColors.hairline,
                ),
              ),
          ],
        ),
      ),
    );
  }

  bool get _isToday {
    final now = DateTime.now();
    return person.birthMonth == now.month && person.birthDay == now.day;
  }

  /// 副标题：类型 + 年龄。
  String get _subtitle {
    final parts = <String>[];

    parts.add(person.kind == PersonKind.anime ? '动漫角色' : '身边的人');

    // 有出生年份才显示年龄
    final year = person.birthYear;
    if (year != null && year > 0) {
      final now = DateTime.now();
      var age = now.year - year;
      // 今年生日还没到，年龄要减一
      final today = DateTime(now.year, now.month, now.day);
      final thisYearBirthday = DateTime(now.year, person.birthMonth, person.birthDay);
      if (thisYearBirthday.isAfter(today)) age -= 1;
      if (age > 0 && age < 150) parts.add('$age 岁');
    }

    return parts.join(' · ');
  }
}
