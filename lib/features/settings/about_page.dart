/// 关于页。
///
/// 包含：应用简介、版本信息、检查更新、开源致谢、隐私说明。
///
/// **为开源做准备**：页面里所有对外链接都指向 GitHub 仓库，
/// 版权与许可证信息完整列出，便于他人审计与复用。
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/theme/app_text_styles.dart';
import '../../data/services/update_service.dart';
import '../../shared/widgets/app_icon.dart';
import '../../shared/widgets/app_widgets.dart';

/// 关于页。
class AboutPage extends ConsumerWidget {
  /// 创建页面。
  const AboutPage({super.key});

  /// 仓库地址（开源后填写真实地址）。
  static const String repoUrl = 'https://github.com/zhaogb612/SC_SuiFa';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
    final updateState = ref.watch(updateCheckProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: AppIconButton(
          assetPath: AppIcons.arrowLeft,
          semanticLabel: '返回',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('关于'),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: AppSpacing.huge),
        children: [
          _buildHero(context),
          const SizedBox(height: AppSpacing.xxl),
          _buildSection('版本', [
            _InfoRow(
              label: '当前版本',
              value: AppVersion.current.full,
            ),
            _UpdateRow(state: updateState),
          ]),
          _buildSection('简介', [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.sm,
              ),
              child: Text(
                '岁笺是一本私人的生日与日记簿。'
                '记录你喜欢的动漫角色和身边人的生日，'
                '用倒计时提醒你，并附一本可以上锁的日记。\n\n'
                '所有数据只保存在这台手机上，'
                '没有账号，没有云端，永不上传。',
                style: AppTextStyles.body.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ]),
          _buildSection('开源', [
            _ActionRow(
              iconPath: AppIcons.share,
              label: '源代码',
              subtitle: 'GitHub',
              onTap: () => _openUrl(repoUrl),
            ),
            _ActionRow(
              iconPath: AppIcons.notebook,
              label: '开源许可证',
              subtitle: 'MIT License',
              onTap: () => _showLicense(context),
            ),
          ]),
          _buildSection('隐私', [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.sm,
              ),
              child: Text(
                '本应用不收集任何个人信息，'
                '不集成任何分析或崩溃上报 SDK。\n\n'
                '唯一的网络请求发生在你主动「检查更新」时，'
                '以及搜索内置数据集未收录的角色时。',
                style: AppTextStyles.caption,
              ),
            ),
          ]),
          _buildSection('数据来源', [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.sm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '内置角色数据来自 Bangumi 与 AniList，'
                    '以 Bangumi 的中文名为主。\n\n'
                    '在线搜索会实时请求这两个站点的公开接口。'
                    '未联网时仍可使用内置的 829 个角色。',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.textSecondary,
                      height: 1.6,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    '角色及相关作品版权归原作者与版权方所有，'
                    '本应用仅作个人记录与展示之用。',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.textTertiary,
                      height: 1.6,
                    ),
                  ),
                ],
              ),
            ),
          ]),

          _buildSection('致谢', [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.sm,
              ),
              child: Text(
                '· Bangumi 番组计划 — 角色数据\n'
                '· AniList — 补充数据\n'
                '· lunar — 农历与黄历推算\n'
                '· Flutter — 应用框架\n\n'
                '全部界面图标为项目自绘 SVG，未使用图标字体或表情符号。',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.textSecondary,
                  height: 1.7,
                ),
              ),
            ),
          ]),
        ],
      ),
    );
  }

  Widget _buildHero(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      child: Row(
        children: [
          // 黑色线稿版蛋糕图标。
          //
          // 为什么用黑色而非蓝色方块：
          // 关于页是纯文字的信息页，放一块蓝色渐变图标会显得突兀。
          // 单色线稿与页面其他 SVG 图标风格一致，更像「品牌标识」
          // 而不是「截图里贴了个 App 图标」。
          Image.asset(
            'assets/images/app_icon_black.png',
            width: 56,
            height: 56,
            fit: BoxFit.contain,
            // 深色模式下把纯黑图标反相成白色，
            // 否则黑图标在深底上看不见
            color: AppPalette.of(context).isDark ? Colors.white : null,
            colorBlendMode: BlendMode.srcIn,
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('岁笺', style: AppTextStyles.h1),
                const SizedBox(height: 2),
                Text(
                  '记录年岁，写给时间',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSection(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.xl,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: Text(title, style: AppTextStyles.overline),
        ),
        ...children,
      ],
    );
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.parse(url);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  void _showLicense(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('MIT License'),
        content: SingleChildScrollView(
          child: Text(
            'Copyright (c) 2026 岁笺 contributors\n\n'
            'Permission is hereby granted, free of charge, to any person '
            'obtaining a copy of this software and associated documentation '
            'files (the "Software"), to deal in the Software without '
            'restriction, including without limitation the rights to use, '
            'copy, modify, merge, publish, distribute, sublicense, and/or '
            'sell copies of the Software, and to permit persons to whom the '
            'Software is furnished to do so, subject to the following '
            'conditions:\n\n'
            'The above copyright notice and this permission notice shall be '
            'included in all copies or substantial portions of the Software.\n\n'
            'THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.',
            style: AppTextStyles.caption,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('知道了'),
          ),
        ],
      ),
    );
  }
}

/// 信息行。
class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: [
          Text(label, style: AppTextStyles.body),
          const Spacer(),
          Text(
            value,
            style: AppTextStyles.numberSmall.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// 检查更新行。
class _UpdateRow extends ConsumerWidget {
  const _UpdateRow({required this.state});

  final AsyncValue<UpdateCheckResult>? state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('新版本', style: AppTextStyles.body),
              const Spacer(),
              _buildAction(context, ref),
            ],
          ),
          if (state != null) ...[
            const SizedBox(height: AppSpacing.sm),
            _buildResult(context, ref),
          ],
        ],
      ),
    );
  }

  Widget _buildAction(BuildContext context, WidgetRef ref) {
    if (state?.isLoading ?? false) {
      return Text(
        '检查中…',
        style: AppTextStyles.caption.copyWith(
          color: AppColors.textTertiary,
        ),
      );
    }

    return TextButton(
      onPressed: () => ref.read(updateCheckProvider.notifier).check(),
      style: TextButton.styleFrom(
        padding: EdgeInsets.zero,
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(state?.hasValue == true ? '重新检查' : '检查更新'),
    );
  }

  Widget _buildResult(BuildContext context, WidgetRef ref) {
    final value = state;
    if (value == null) return const SizedBox.shrink();

    if (value.hasError) {
      return Text(
        '检查失败：${value.error}',
        style: AppTextStyles.caption.copyWith(color: AppColors.danger),
      );
    }

    final result = value.value;
    if (result == null) return const SizedBox.shrink();

    if (result.error != null) {
      return Text(
        result.error!,
        style: AppTextStyles.caption.copyWith(
          color: AppColors.textTertiary,
        ),
      );
    }

    if (!result.hasUpdate) {
      return Text(
        '已是最新版本',
        style: AppTextStyles.caption.copyWith(color: AppColors.success),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.primarySoft,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '发现新版本 ${result.latestVersion}',
                style: AppTextStyles.bodyStrong.copyWith(
                  color: AppColors.primary,
                ),
              ),
              if (result.releaseNotes != null &&
                  result.releaseNotes!.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  result.releaseNotes!,
                  style: AppTextStyles.caption,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              if (result.releaseUrl != null)
                TextButton(
                  onPressed: () async {
                    final uri = Uri.parse(result.releaseUrl!);
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  },
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text('前往下载'),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 可点击行。
class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.iconPath,
    required this.label,
    required this.subtitle,
    required this.onTap,
  });

  final String iconPath;
  final String label;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
    return Material(
      color: AppColors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          child: Row(
            children: [
              AppIcon(iconPath, size: 18, color: AppColors.textSecondary),
              const SizedBox(width: AppSpacing.md),
              Text(label, style: AppTextStyles.body),
              const Spacer(),
              Text(
                subtitle,
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              AppIcon(
                AppIcons.chevronRight,
                size: 14,
                color: AppColors.textTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
