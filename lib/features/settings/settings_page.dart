/// 设置页。
///
/// 入口页，汇总所有可配置项。
/// 权限相关的细项在 `permissions_page.dart`。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/providers.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_icon.dart';
import 'permissions_page.dart';

/// 设置页。
class SettingsPage extends ConsumerWidget {
  /// 创建页面。
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dataset = ref.watch(characterDatasetProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        children: [
          const SizedBox(height: AppSpacing.sm),
          _SettingsGroup(
            title: '提醒',
            children: [
              _SettingsTile(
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
          _SettingsGroup(
            title: '数据',
            children: [
              _SettingsTile(
                iconPath: AppIcons.download,
                label: '角色数据集',
                subtitle: dataset.isEmpty
                    ? '未加载（搜索不可用）'
                    : '版本 ${dataset.meta.version} · ${dataset.length} 条',
                enabled: false,
              ),
              _SettingsTile(
                iconPath: AppIcons.upload,
                label: '导出备份',
                subtitle: '即将支持',
                enabled: false,
              ),
            ],
          ),
          _SettingsGroup(
            title: '关于',
            children: [
              _SettingsTile(
                iconPath: AppIcons.notebook,
                label: '角色生日簿',
                subtitle: '版本 0.7.0',
                enabled: false,
              ),
              _SettingsTile(
                iconPath: AppIcons.lock,
                label: '隐私说明',
                subtitle: '所有数据仅保存在本机，永不上传',
                enabled: false,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxl),
        ],
      ),
    );
  }
}

/// 设置分组。
class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(
            left: AppSpacing.lg,
            top: AppSpacing.xl,
            bottom: AppSpacing.sm,
          ),
          child: Text(title, style: AppTextStyles.caption),
        ),
        ...children,
      ],
    );
  }
}

/// 设置项。
class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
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
                size: 20,
                color: enabled
                    ? AppColors.primary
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
                    const SizedBox(height: AppSpacing.xxs),
                    Text(subtitle, style: AppTextStyles.label),
                  ],
                ),
              ),
              if (enabled && onTap != null)
                AppIcon(
                  AppIcons.chevronRight,
                  size: 16,
                  color: AppColors.textSecondary,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
