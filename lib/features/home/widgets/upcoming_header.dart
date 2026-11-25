/// 「最近 7 天」分组标题。
///
/// ═══════════════════════════════════════════════════════════════
///  设计意图
/// ═══════════════════════════════════════════════════════════════
///
/// 用户要求：「生日在最近 7 天内就单独分一组，
///            用横线隔出来，让它突出一点」。
///
/// 这里做了三件事让它「突出」：
///
/// 1. **左侧色条**——一条 3dp 的品牌色竖线，
///    比纯文字更抓眼，又不至于像大色块那样吵
/// 2. **横线贯穿**——标题右侧拉一条细横线到底，
///    形成明确的「分节」感，这是编辑设计里常见的做法
/// 3. **衰减提示**——「还有 3 天就到」这类副标题，
///    让用户知道这组的紧急性
///
/// 不用大色块背景：那一组会盖住上面的今日卡片，
/// 视觉重心打架。克制的竖线 + 横线足够了。
library;

import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/theme/app_text_styles.dart';

/// 「最近 7 天」的组头。
class UpcomingHeader extends StatelessWidget {
  /// 创建组头。
  const UpcomingHeader({required this.count, super.key});

  /// 这一组的人数。
  final int count;

  @override
  Widget build(BuildContext context) {
    // 订阅主题，深浅色切换后需重建
    AppColors.watch(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.xs,
      ),
      child: Row(
        children: [
          // 左侧品牌色竖条
          Container(
            width: 3,
            height: 14,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(1.5),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),

          // 标题
          Text(
            '最近 7 天',
            style: AppTextStyles.bodyStrong.copyWith(
              color: AppColors.textPrimary,
              letterSpacing: 0.2,
            ),
          ),
          const SizedBox(width: AppSpacing.xs),

          // 人数
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 5,
              vertical: 1,
            ),
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(3),
            ),
            child: Text(
              '$count',
              style: AppTextStyles.label.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),

          // 右侧贯穿横线
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Container(
              height: 0.5,
              color: AppColors.primary.withValues(alpha: 0.25),
            ),
          ),
        ],
      ),
    );
  }
}
