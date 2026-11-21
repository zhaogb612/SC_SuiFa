/// 日记首页：普通日记列表 + 加密日记入口。
///
/// 加密日记默认上锁，点击后进入解锁流程。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/theme/app_text_styles.dart';
import '../../domain/models/diary_entry.dart';
import '../../shared/widgets/app_icon.dart';
import '../../shared/widgets/app_widgets.dart';
import 'diary_editor_page.dart';
import 'diary_providers.dart';
import 'encrypted_diary_page.dart';

/// 日记首页。
class DiaryPage extends ConsumerWidget {
  /// 创建页面。
  const DiaryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncEntries = ref.watch(diaryListProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('日记'),
        actions: [
          AppIconButton(
            assetPath: AppIcons.lock,
            semanticLabel: '加密日记',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const EncryptedDiaryPage(),
              ),
            ),
          ),
        ],
      ),
      body: asyncEntries.when(
        data: (entries) => entries.isEmpty
            ? EmptyState(
                iconPath: AppIcons.notebook,
                title: '还没有日记',
                description: '记录今天发生了什么吧',
                actionLabel: '写一篇',
                onAction: () => _openEditor(context, ref),
              )
            : _buildList(context, ref, entries),
        loading: () => const LoadingState(),
        error: (e, _) => ErrorState(
          message: '读取日记失败',
          onRetry: () => ref.invalidate(diaryListProvider),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openEditor(context, ref),
        child: const AppIcon(
          AppIcons.plus,
          size: 24,
          color: AppColors.white,
          semanticLabel: '写日记',
        ),
      ),
    );
  }

  Widget _buildList(
    BuildContext context,
    WidgetRef ref,
    List<DiaryEntry> entries,
  ) {
    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      itemCount: entries.length,
      separatorBuilder: (_, __) => const Divider(indent: AppSpacing.lg),
      itemBuilder: (context, index) {
        final entry = entries[index];
        return _DiaryTile(
          entry: entry,
          onTap: () => _openEditor(context, ref, entry: entry),
        );
      },
    );
  }

  Future<void> _openEditor(
    BuildContext context,
    WidgetRef ref, {
    DiaryEntry? entry,
  }) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => DiaryEditorPage(entry: entry, encrypted: false),
      ),
    );
  }
}

/// 日记列表项。
class _DiaryTile extends StatelessWidget {
  const _DiaryTile({required this.entry, required this.onTap});

  final DiaryEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('M 月 d 日 EEEE', 'zh_CN');

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  dateFormat.format(entry.entryDate),
                  style: AppTextStyles.label,
                ),
                if (entry.mood != null) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    entry.mood!.label,
                    style: AppTextStyles.label.copyWith(
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              entry.displayTitle,
              style: AppTextStyles.bodyStrong,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (entry.preview.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xxs),
              Text(
                entry.preview,
                style: AppTextStyles.caption,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
