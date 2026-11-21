/// 设置页。
///
/// 设计：分组列表，无卡片边框，靠留白与 overline 小标题组织。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/providers.dart';
import '../../core/theme/app_text_styles.dart';
import '../../data/services/update_service.dart';
import '../../shared/widgets/app_icon.dart';
import 'about_page.dart';
import 'permissions_page.dart';

/// 设置页。
class SettingsPage extends ConsumerWidget {
  /// 创建页面。
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dataset = ref.watch(characterDatasetProvider);
    final datasetReady = ref.watch(datasetReadyProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: AppSpacing.huge),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.xl,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              child: Text('设置', style: AppTextStyles.h1),
            ),

            _Section(
              title: '提醒',
              children: [
                _Row(
                  iconPath: AppIcons.shield,
                  label: '权限与提醒',
                  subtitle: '通知、精确闹钟、后台可靠性',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const PermissionsPage(),
                    ),
                  ),
                ),
              ],
            ),

            _Section(
              title: '数据',
              children: [
                _Row(
                  iconPath: AppIcons.download,
                  label: '角色数据集',
                  subtitle: !datasetReady
                      ? '正在加载…'
                      : dataset.isEmpty
                          ? '未加载'
                          : '${dataset.meta.version} · ${dataset.length} 条',
                  enabled: false,
                ),
                _Row(
                  iconPath: AppIcons.upload,
                  label: '导出备份',
                  subtitle: '即将支持',
                  enabled: false,
                ),
              ],
            ),

            _Section(
              title: '关于',
              children: [
                _Row(
                  iconPath: AppIcons.notebook,
                  label: '关于岁笺',
                  subtitle: AppVersion.current.version,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const AboutPage(),
                    ),
                  ),
                ),
                _Row(
                  iconPath: AppIcons.lock,
                  label: '隐私',
                  subtitle: '数据只在本机，永不上传',
                  enabled: false,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 分组。
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.xl,
            AppSpacing.lg,
            AppSpacing.xs,
          ),
          child: Text(title, style: AppTextStyles.overline),
        ),
        ...children,
      ],
    );
  }
}

/// 设置项。
class _Row extends StatelessWidget {
  const _Row({
    required this.iconPath,
    required this.label,
    required this.subtitle,
    this.onTap,
    this.enabled = true,
  });

  final String iconPath;
  final String label;
  final String subtitle;
  final VoidCallback? onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          child: Row(
            children: [
              AppIcon(
                iconPath,
                size: 18,
                color: enabled
                    ? AppColors.textSecondary
                    : AppColors.textDisabled,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: AppTextStyles.body.copyWith(
                        color: enabled
                            ? AppColors.textPrimary
                            : AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(subtitle, style: AppTextStyles.caption),
                  ],
                ),
              ),
              if (enabled && onTap != null)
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
