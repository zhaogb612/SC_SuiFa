/// 外观设置页：主题模式 + 动态取色。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/theme_settings.dart';
import '../../shared/widgets/app_icon.dart';

/// 外观设置页。
class AppearancePage extends ConsumerWidget {
  /// 创建页面。
  const AppearancePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = AppPalette.of(context);
    final settings = ref.watch(themeSettingsProvider);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        leading: AppIconButton(
          assetPath: AppIcons.arrowLeft,
          semanticLabel: '返回',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('外观'),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: AppSpacing.huge),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.xs,
            ),
            child: Text(
              '主题',
              style: AppTextStyles.overline.copyWith(
                color: palette.textTertiary,
              ),
            ),
          ),
          for (final mode in AppThemeMode.values)
            _ThemeOption(
              mode: mode,
              selected: settings.mode == mode,
              palette: palette,
              onTap: () => ref
                  .read(themeSettingsProvider.notifier)
                  .setMode(mode),
            ),

          const SizedBox(height: AppSpacing.xl),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.xs,
            ),
            child: Text(
              '动态取色',
              style: AppTextStyles.overline.copyWith(
                color: palette.textTertiary,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              children: [
                AppIcon(
                  AppIcons.image,
                  size: 18,
                  color: palette.textSecondary,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '从壁纸提取主色',
                        style: AppTextStyles.body.copyWith(
                          color: palette.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '需要 Android 12 及以上。关闭时使用固定的品牌蓝。',
                        style: AppTextStyles.caption.copyWith(
                          color: palette.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: settings.useDynamicColor,
                  onChanged: (v) => ref
                      .read(themeSettingsProvider.notifier)
                      .setUseDynamicColor(v),
                ),
              ],
            ),
          ),

          const SizedBox(height: AppSpacing.xl),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: palette.surfaceSunken,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '关于深色模式',
                    style: AppTextStyles.bodyStrong.copyWith(
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '深色配色不是简单地把浅色反转——'
                    '背景用近黑而非纯黑，主色会提亮，'
                    '以免在深底上显得发闷。',
                    style: AppTextStyles.caption.copyWith(
                      color: palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 一个主题选项。
class _ThemeOption extends StatelessWidget {
  const _ThemeOption({
    required this.mode,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final AppThemeMode mode;
  final bool selected;
  final AppPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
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
                _iconOf(mode),
                size: 18,
                color: selected ? palette.primary : palette.textSecondary,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  mode.label,
                  style: AppTextStyles.body.copyWith(
                    color: selected ? palette.primary : palette.textPrimary,
                    fontWeight:
                        selected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
              if (selected)
                AppIcon(
                  AppIcons.shield,
                  size: 16,
                  color: palette.primary,
                  semanticLabel: '已选中',
                ),
            ],
          ),
        ),
      ),
    );
  }

  static String _iconOf(AppThemeMode mode) => switch (mode) {
        AppThemeMode.system => AppIcons.settings,
        AppThemeMode.light => AppIcons.image,
        AppThemeMode.dark => AppIcons.lock,
      };
}
