/// 今日寿星卡片。
///
/// ═══════════════════════════════════════════════════════════════
///  设计演进
/// ═══════════════════════════════════════════════════════════════
///
/// v0.44：底色用 AppColors.ink（近黑块）——太刺眼
/// v0.45：改为 primarySoft 淡蓝底 + 1px 品牌色描边
/// v0.48：用户反馈「还有一层描边和荧光，显得不好看」
///
/// 现在（v0.51）：
/// · **去掉描边**——描边让卡片显得像「被框住的告警框」
/// · **去掉大色块**——只用一个极淡的 tint 区分层级
/// · 靠留白、圆角、字号建立结构，不靠颜色
///
/// 大厂的做法（iOS 健康、Harmony OS 日程）都是：
/// 卡片本身几乎无装饰，全靠排版和间距区分信息层级。
/// 这个卡片现在也是这个思路。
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

    // 极淡的背景：刚够区分出「这是一张卡」，不构成色块
    // 浅色用 4% 品牌色，深色用标准面板色
    final bg = AppColors.isDark
        ? AppColors.surfaceSunken
        : AppColors.primary.withValues(alpha: 0.04);

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        splashColor: AppColors.primary.withValues(alpha: 0.05),
        highlightColor: AppColors.primary.withValues(alpha: 0.03),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── 顶部：图标 + 文案 ────────────────────────
              Row(
                children: [
                  AppIcon(
                    AppIcons.cake,
                    size: 14,
                    color: AppColors.primary,
                    semanticLabel: '今天生日',
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    '今天生日',
                    style: AppTextStyles.label.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const Spacer(),
                  // 右侧箭头移到这里，和标签同一行——
                  // 底部留白更干净
                  if (onTap != null)
                    AppIcon(
                      AppIcons.chevronRight,
                      size: 14,
                      color: AppColors.textDisabled,
                      semanticLabel: '查看详情',
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),

              if (isMultiple)
                _buildMultiple()
              else
                _buildSingle(primary),
            ],
          ),
        ),
      ),
    );
  }

  /// 单人：头像 + 名字。
  Widget _buildSingle(Person person) {
    return Row(
      children: [
        AppAvatar(
          name: person.displayName,
          size: 44,
          imagePath: person.avatarPath,
          imageUrl: person.avatarUrl,
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                person.displayName,
                style: AppTextStyles.h3.copyWith(
                  color: AppColors.textPrimary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (person.originalName != null) ...[
                const SizedBox(height: 2),
                Text(
                  person.originalName!,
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
      ],
    );
  }

  /// 多人：头像叠放 + 名字列表。
  Widget _buildMultiple() {
    final shown = persons.take(3).toList();
    final rest = persons.length - shown.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            // 头像叠放
            SizedBox(
              width: 44.0 + (shown.length - 1) * 26,
              height: 44,
              child: Stack(
                children: [
                  for (var i = 0; i < shown.length; i++)
                    Positioned(
                      left: i * 26.0,
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          // 用背景色描一圈，让叠放的头像有分隔
                          border: Border.all(
                            color: AppColors.isDark
                                ? AppColors.surfaceSunken
                                : AppColors.background,
                            width: 2,
                          ),
                        ),
                        child: AppAvatar(
                          name: shown[i].displayName,
                          size: 40,
                          imagePath: shown[i].avatarPath,
                          imageUrl: shown[i].avatarUrl,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                persons.map((p) => p.displayName).join('、'),
                style: AppTextStyles.bodyStrong.copyWith(
                  color: AppColors.textPrimary,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        if (rest > 0) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            '还有 $rest 位',
            style: AppTextStyles.label.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
        ],
      ],
    );
  }
}
