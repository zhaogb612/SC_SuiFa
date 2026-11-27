/// 设置页。
///
/// 所有项目均可点击并真正可用。之前「导出备份」「角色数据集」
/// 「隐私」三项被硬编码为 `enabled: false`，点击无反应，
/// 这属于未完成而非占位。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_preferences.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/display_settings.dart';
import '../../core/providers.dart';
import '../../core/theme/app_text_styles.dart';
import '../../data/services/backup_service.dart';
import '../../data/services/update_service.dart';
import '../../shared/widgets/app_icon.dart';
import 'about_page.dart';
import '../stats/stats_page.dart';
import '../home/home_providers.dart';
import '../home/person_detail_page.dart';
import 'tutorial_page.dart';
import 'appearance_page.dart';
import 'backup_page.dart';
import 'dataset_page.dart';
import 'onboarding_page_view.dart';
import 'permissions_page.dart';
import 'privacy_page.dart';

/// 设置页。
class SettingsPage extends ConsumerWidget {
  /// 创建页面。
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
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

            // ── 外观 ──────────────────────────────────────────
            _Section(
              title: '外观',
              children: [
                _Row(
                  iconPath: AppIcons.image,
                  label: '主题',
                  subtitle: '浅色 / 深色 / 跟随系统',
                  onTap: () => _push(context, const AppearancePage()),
                ),
                _SwitchRow(
                  iconPath: AppIcons.notebook,
                  label: '显示类型标签',
                  subtitle: '在列表里标注「动漫角色」或「身边的人」',
                  value: ref.watch(displaySettingsProvider).showPersonKindTag,
                  onChanged: (v) => ref
                      .read(displaySettingsProvider.notifier)
                      .setShowPersonKindTag(v),
                ),
              ],
            ),

            _Section(
              title: '提醒',
              children: [
                _Row(
                  iconPath: AppIcons.shield,
                  label: '权限与提醒',
                  subtitle: '通知、精确闹钟、后台可靠性',
                  onTap: () => _push(context, const PermissionsPage()),
                ),
              ],
            ),

            _Section(
              title: '数据',
              children: [
                _Row(
                  iconPath: AppIcons.chart,
                  label: '数据统计',
                  subtitle: '生日、日记、备忘录的汇总',
                  onTap: () => _push(
                    context,
                    // 注意：onOpenPerson / onRemovePerson 里**不能**用
                    // 设置页的 context 去 push——那时当前路由已经是统计页，
                    // 用错误的 context 会导致导航栈混乱、点了没反应。
                    //
                    // 正确做法：把跳转做成「返回一个回调」，
                    // 由统计页自己用它的 context 执行。
                    // 这里直接传导航器实例，避免 context 作用域问题。
                    Builder(
                      builder: (statsContext) => StatsPage(
                        onOpenPerson: (id) => Navigator.of(statsContext).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                PersonDetailPage(personId: id),
                          ),
                        ),
                        onRemovePerson: (id) async {
                          await ref
                              .read(personRepositoryProvider)
                              .delete(id);
                        },
                      ),
                    ),
                  ),
                ),
                _Row(
                  iconPath: AppIcons.download,
                  label: '角色数据集',
                  subtitle: !datasetReady
                      ? '正在加载…'
                      : dataset.isEmpty
                          ? '未加载'
                          : '${dataset.meta.version} · ${dataset.length} 条',
                  onTap: () => _push(context, const DatasetPage()),
                ),
                _Row(
                  iconPath: AppIcons.upload,
                  label: '备份与恢复',
                  subtitle: '导出或导入你的数据',
                  onTap: () => _push(context, const BackupPage()),
                ),
              ],
            ),

            _Section(
              title: '隐私与关于',
              children: [
                _Row(
                  iconPath: AppIcons.lock,
                  label: '隐私说明',
                  subtitle: '数据如何存放、何时联网',
                  onTap: () => _push(context, const PrivacyPage()),
                ),
                _Row(
                  iconPath: AppIcons.share,
                  label: '关于岁笺',
                  subtitle: AppVersion.current.version,
                  onTap: () => _push(context, const AboutPage()),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _push(BuildContext context, Widget page) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => page),
    );
  }
}


/// 带开关的设置行。
///
/// 与 _Row 的区别：右侧是 Switch 而非箭头，
/// 点击整行或拨动开关都能切换。
class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.iconPath,
    required this.label,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String iconPath;
  final String label;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);
    return Material(
      color: AppColors.transparent,
      child: InkWell(
        onTap: () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: [
              AppIcon(
                iconPath,
                size: 18,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: AppTextStyles.body),
                    const SizedBox(height: 1),
                    Text(subtitle, style: AppTextStyles.caption),
                  ],
                ),
              ),
              Switch.adaptive(
                value: value,
                onChanged: onChanged,
                activeTrackColor: AppColors.primary,
              ),
            ],
          ),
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
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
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
    required this.onTap,
    this.trailing,
  });

  final String iconPath;
  final String label;
  final String subtitle;
  final VoidCallback onTap;

  /// 右侧附加控件（如「图文」按钮）。为 null 时显示箭头。
  final Widget? trailing;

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
              AppIcon(
                iconPath,
                size: 18,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: AppTextStyles.body),
                    const SizedBox(height: 1),
                    Text(subtitle, style: AppTextStyles.caption),
                  ],
                ),
              ),
              if (trailing != null)
                trailing!
              else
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
