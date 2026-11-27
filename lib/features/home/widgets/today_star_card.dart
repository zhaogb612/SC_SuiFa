/// 今日寿星卡片。
///
/// ═══════════════════════════════════════════════════════════════
///  配色改版说明
/// ═══════════════════════════════════════════════════════════════
///
/// 用户反馈：「黑白模式下今日生日的标签卡片太显眼，颜色要优化」。
///
/// 旧版用 `AppColors.ink` 作为卡片底色：
/// · 浅色模式下 ink 是 #0F1A2E，一整块近黑，占屏幕上方大半，
///   视觉重量远超页面其他元素——像一块补丁贴在白纸上
/// · 深色模式下 ink 是近白，同样刺眼
///
/// 现在改为**柔和的品牌色浅底 + 细边框**：
/// · 浅色：极淡的蓝白（primarySoft）
/// · 深色：深一层的面板色（surfaceSunken）
/// · 用品牌色描边强调「今天」这个特殊性，而不是靠大色块
///
/// 这也符合全站的设计约定：卡片不用重色块，
/// 靠层级和留白建立结构。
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

    // 浅色用极淡的品牌色，深色用面板色——都不刺眼
    final bg = AppColors.isDark
        ? AppColors.surfaceSunken
        : AppColors.primarySoft;

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        splashColor: AppColors.primary.withValues(alpha: 0.06),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            // 一像素品牌色描边，强调「今天」而不压过内容
            border: Border.all(
              color: AppColors.primary.withValues(alpha: 0.18),
            ),
          ),
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 顶部：小标签
              Row(
                children: [
                  AppIcon(
                    AppIcons.cake,
                    size: 13,
                    color: AppColors.primary,
                    semanticLabel: '今天生日',
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    '今天生日',
                    style: AppTextStyles.label.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.3,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),

              // 主信息：头像 + 名字
              Row(
                children: [
                  if (!isMultiple)
                    AppAvatar(
                      name: primary.displayName,
                      size: 40,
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
                          style: AppTextStyles.h3.copyWith(
                            color: AppColors.textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (!isMultiple && primary.originalName != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            primary.originalName!,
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
                  AppIcon(
                    AppIcons.chevronRight,
                    size: 16,
                    color: AppColors.textTertiary,
                    semanticLabel: '查看详情',
                  ),
                ],
              ),

              // 多人时列出头像
              if (isMultiple) ...[
                const SizedBox(height: AppSpacing.md),
                SizedBox(
                  height: 34,
                  child: Stack(
                    children: [
                      for (var i = 0; i < persons.length && i < 6; i++)
                        Positioned(
                          left: i * 24.0,
                          child: AppAvatar(
                            name: persons[i].displayName,
                            size: 34,
                            imagePath: persons[i].avatarPath,
                            imageUrl: persons[i].avatarUrl,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
