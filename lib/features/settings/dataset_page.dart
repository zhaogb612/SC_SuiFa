/// 角色数据集详情页。
///
/// 让用户了解本地收录了多少角色、覆盖哪些作品、是什么时候的版本。
/// 之前这一项在设置里是灰的，点了没反应。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/providers.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_icon.dart';
import '../../shared/widgets/app_widgets.dart';

/// 数据集详情页。
class DatasetPage extends ConsumerWidget {
  /// 创建页面。
  const DatasetPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
    final asyncDataset = ref.watch(characterDatasetFutureProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: AppIconButton(
          assetPath: AppIcons.arrowLeft,
          semanticLabel: '返回',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('角色数据集'),
      ),
      body: asyncDataset.when(
        data: (dataset) {
          if (dataset.isEmpty) {
            return const EmptyState(
              iconPath: AppIcons.notebook,
              title: '数据集未加载',
              description: '搜索仍可使用在线数据库，但响应会更慢',
            );
          }
          return _buildContent(context, dataset);
        },
        loading: () => const LoadingState(message: '加载中'),
        error: (e, _) => ErrorState(
          message: '加载失败',
          onRetry: () => ref.invalidate(characterDatasetFutureProvider),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, dynamic dataset) {
    final generated = dataset.meta.generatedAt as DateTime?;
    final dateFormat = DateFormat('yyyy 年 M 月 d 日', 'zh_CN');

    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.huge),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${dataset.length}',
                style: AppTextStyles.display,
              ),
              const SizedBox(width: AppSpacing.xs),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('位角色', style: AppTextStyles.caption),
              ),
            ],
          ),
        ),

        _InfoRow(
          label: '数据版本',
          value: dataset.meta.version as String,
        ),
        if (generated != null)
          _InfoRow(
            label: '生成时间',
            value: dateFormat.format(generated.toLocal()),
          ),
        _InfoRow(
          label: '数据来源',
          value: (dataset.meta.sources as List).join('、'),
        ),

        const SizedBox(height: AppSpacing.xl),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.surfaceSunken,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AppIcon(
                      AppIcons.search,
                      size: 14,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Text('搜索不到怎么办', style: AppTextStyles.bodyStrong),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '本地数据集收录了热门与经典角色，但不可能穷尽所有。'
                  '搜索结果为空时会自动查询在线数据库，'
                  '线上同样没有的话，可以手动录入生日。',
                  style: AppTextStyles.caption,
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: AppSpacing.xl),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Text(
            '数据集随应用版本更新。新番角色会在后续版本中补入。',
            style: AppTextStyles.label.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          Text(label, style: AppTextStyles.body),
          const Spacer(),
          Text(
            value,
            style: AppTextStyles.numberSmall,
          ),
        ],
      ),
    );
  }
}
