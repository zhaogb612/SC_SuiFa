/// 生日列表项。
///
/// ═══════════════════════════════════════════════════════════════
///  设计要点
/// ═══════════════════════════════════════════════════════════════
///
/// 旧版的问题：每行都包一张圆角卡片 + 1px 边框，
/// 整屏看上去像「一堆小盒子」，这是典型的 AI 风格。
///
/// 新版参考 Notion / Linear 的做法：
/// · 不用卡片，用**留白 + 极浅分隔线**
/// · 天数用大字号+深墨色，成为视觉重心
/// · 今天生日的行左侧有一条品牌色标记，而非整行染色
/// · 头像尺寸缩小，让它退居次要
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/birthday_countdown.dart';
import '../../../shared/widgets/app_icon.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../core/display_settings.dart';
import '../../../domain/models/person.dart';
import '../home_providers.dart';

/// 单个人物的列表项。
class BirthdayTile extends ConsumerWidget {
  /// 创建列表项。
  const BirthdayTile({
    required this.item,
    super.key,
    this.onTap,
    this.showDivider = true,
  });

  /// 人物 + 倒计时。
  final PersonWithCountdown item;

  /// 点击回调。
  final VoidCallback? onTap;

  /// 是否显示底部分隔线（最后一行通常不显示）。
  final bool showDivider;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);

    // 是否显示类型标签（用户可在设置里关闭）
    final showKindTag =
        ref.watch(displaySettingsProvider).showPersonKindTag;
    final person = item.person;
    final countdown = item.countdown;
    final isToday = countdown.isToday;

    return Material(
      color: AppColors.transparent,
      child: InkWell(
        onTap: onTap,
        splashColor: AppColors.primarySoft,
        highlightColor: AppColors.primarySoft.withValues(alpha: 0.5),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.md,
              ),
              child: Row(
                children: [
                  _buildLeading(isToday),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
              child: _buildInfo(person, countdown, showKindTag),
            ),
                  const SizedBox(width: AppSpacing.md),
                  _buildTrailing(countdown),
                ],
              ),
            ),
            if (showDivider)
              Padding(
                padding: const EdgeInsets.only(left: AppSpacing.lg + 36),
                child: Container(height: 1, color: AppColors.hairline),
              ),
          ],
        ),
      ),
    );
  }

  /// 左侧：今天用色条标记，其余是头像。
  Widget _buildLeading(bool isToday) {
    if (isToday) {
      return SizedBox(
        width: 28,
        height: 28,
        child: Center(
          child: Container(
            width: 3,
            height: 20,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
      );
    }

    return AppAvatar(
      name: item.person.displayName,
      size: 28,
      imagePath: item.person.avatarPath,
      imageUrl: item.person.avatarUrl,
    );
  }

  /// 中间：名称 + 日期。
  Widget _buildInfo(
    dynamic person,
    BirthdayCountdown countdown,
    bool showKindTag,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          children: [
            if (person.isFavorite as bool) ...[
              AppIcon(
                AppIcons.heart,
                size: 11,
                color: AppColors.primary,
                semanticLabel: '已收藏',
              ),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                person.displayName as String,
                style: AppTextStyles.bodyStrong.copyWith(
                  color: countdown.isToday
                      ? AppColors.primary
                      : AppColors.textPrimary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        // 第二行：生日日期 + 类型小标签
        //
        // 用户要求：「在人物右下角加个小标签区分身边人/动漫角色，
        // 不用太显眼，让用户明白就可以」。
        //
        // 做法：紧跟在日期后面，用一个极小的描边标签。
        // · 不用填充色块（太抢眼，一排列表会显得花）
        // · 只用 1px 边框 + 9sp 小字 + 弱化色
        // · 动漫角色用品牌色边框，身边人用灰色——颜色即区分
        Row(
          children: [
            Text(
              person.birthdayLabel as String,
              style: AppTextStyles.numberSmall.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            _buildKindTag(person.kind as PersonKind),
          ],
        ),
      ],
    );
  }

  /// 类型小标签：动漫角色 / 身边的人。
  ///
  /// 用户反馈：「角标有点明显，写成一点文字就可以，
  /// 不需要加背景和特殊文字」。
  ///
  /// 所以去掉了描边和字号强调，只留一段极淡的小字：
  /// · 无边框、无背景、无字重
  /// · 10sp，比日期还淡一档
  /// · 用中点分隔而不是方框，视觉上更像「注释」而非「标签」
  Widget _buildKindTag(PersonKind kind) {
    final isAnime = kind == PersonKind.anime;

    return Text(
      isAnime ? '动漫角色' : '身边的人',
      style: AppTextStyles.label.copyWith(
        color: AppColors.textDisabled,
        fontSize: 10,
        height: 1.2,
        letterSpacing: 0,
      ),
    );
  }

  /// 右侧：天数。
  ///
  /// 这是整行的视觉重心——用 18sp 深墨色，
  /// 比名称（15sp）更大更重，形成明确的阅读顺序。
  Widget _buildTrailing(BirthdayCountdown countdown) {
    if (countdown.isToday) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        child: Text(
          '今天',
          style: AppTextStyles.label.copyWith(
            color: AppColors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${countdown.days}',
          style: AppTextStyles.number.copyWith(
            color: countdown.isWithinWeek
                ? AppColors.primary
                : AppColors.ink,
          ),
        ),
        const SizedBox(width: 2),
        Text(
          '天',
          style: AppTextStyles.label.copyWith(
            color: AppColors.textTertiary,
            letterSpacing: 0,
          ),
        ),
      ],
    );
  }
}
