/// 备忘录列表页。
///
/// ═══════════════════════════════════════════════════════════════
///  设计
/// ═══════════════════════════════════════════════════════════════
///
/// 参考笔记/待办应用的做法：
/// · 顶部大标题 + 条目计数
/// · 筛选标签（全部/待办/已完成/有提醒）
/// · 卡片式条目，左侧方形复选框
/// · 已完成条目加删除线并置底
/// · 有提醒的显示提醒时间，过期的标红
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/theme/app_text_styles.dart';
import '../../domain/models/memo.dart';
import '../../shared/widgets/app_icon.dart';
import '../../shared/widgets/app_widgets.dart';
import 'memo_editor_page.dart';
import 'memo_providers.dart';

/// 备忘录列表页。
class MemoPage extends ConsumerWidget {
  /// 创建页面。
  const MemoPage({super.key, this.onOpenSomething});

  /// 已废弃参数，保留签名兼容。
  final VoidCallback? onOpenSomething;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncMemos = ref.watch(filteredMemosProvider);
    final filter = ref.watch(memoFilterProvider);
    final total = ref.watch(memoListProvider).asData?.value.length ?? 0;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildHeader(context, ref, total),
            _buildFilters(ref, filter),
            Expanded(
              child: asyncMemos.when(
                data: (memos) => _buildList(context, ref, memos),
                loading: () => const LoadingState(),
                error: (e, _) => ErrorState(
                  message: '读取失败：$e',
                  onRetry: () => ref.invalidate(memoListProvider),
                ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: _buildFab(context),
    );
  }

  Widget _buildHeader(BuildContext context, WidgetRef ref, int total) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('备忘录', style: AppTextStyles.h1),
                    if (total > 0) ...[
                      const SizedBox(width: AppSpacing.sm),
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          '$total 条',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.textTertiary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  _todayLabel(),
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

  Widget _buildFilters(WidgetRef ref, MemoFilter current) {
    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        children: [
          for (final f in MemoFilter.values)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.xs),
              child: _FilterChip(
                label: f.label,
                selected: current == f,
                onTap: () =>
                    ref.read(memoFilterProvider.notifier).set(f),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildList(BuildContext context, WidgetRef ref, List<Memo> memos) {
    if (memos.isEmpty) {
      return EmptyState(
        iconPath: AppIcons.notebook,
        title: ref.read(memoFilterProvider) == MemoFilter.all
            ? '还没有备忘录'
            : '这个分类下没有条目',
        description: '记点待办或随手写下的想法',
        actionLabel: '新建一条',
        onAction: () => _openEditor(context),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.huge,
      ),
      itemCount: memos.length,
      itemBuilder: (context, index) {
        final memo = memos[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: _MemoCard(
            memo: memo,
            onTap: () => _openEditor(context, memo: memo),
            onToggleDone: () =>
                ref.read(memoRepositoryProvider).toggleDone(memo.id),
            onTogglePinned: () =>
                ref.read(memoRepositoryProvider).togglePinned(memo.id),
          ),
        );
      },
    );
  }

  Widget _buildFab(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Material(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(AppRadius.md),
        elevation: 0,
        child: InkWell(
          onTap: () => _openEditor(context),
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: const SizedBox(
            width: 52,
            height: 52,
            child: Center(
              child: AppIcon(
                AppIcons.plus,
                size: 22,
                color: AppColors.white,
                semanticLabel: '新建备忘录',
              ),
            ),
          ),
        ),
      ),
    );
  }

  static String _todayLabel() {
    const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
    final now = DateTime.now();
    return '${now.year} 年 ${now.month} 月 ${now.day} 日 · '
        '周${weekdays[now.weekday - 1]}';
  }

  Future<void> _openEditor(BuildContext context, {Memo? memo}) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => MemoEditorPage(memo: memo)),
    );
  }
}

/// 筛选标签。
class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primarySoft : AppColors.surfaceSunken,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: 7,
          ),
          child: Text(
            label,
            style: AppTextStyles.caption.copyWith(
              color: selected ? AppColors.primary : AppColors.textSecondary,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}

/// 单条备忘录卡片。
class _MemoCard extends StatelessWidget {
  const _MemoCard({
    required this.memo,
    required this.onTap,
    required this.onToggleDone,
    required this.onTogglePinned,
  });

  final Memo memo;
  final VoidCallback onTap;
  final VoidCallback onToggleDone;
  final VoidCallback onTogglePinned;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 复选框
              GestureDetector(
                onTap: onToggleDone,
                child: Padding(
                  padding: const EdgeInsets.only(top: 2, right: AppSpacing.sm),
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: memo.isDone
                          ? AppColors.primary
                          : Colors.transparent,
                      border: Border.all(
                        color: memo.isDone
                            ? AppColors.primary
                            : AppColors.textTertiary,
                        width: 1.6,
                      ),
                    ),
                    child: memo.isDone
                        ? const Center(
                            child: AppIcon(
                              AppIcons.shield,
                              size: 11,
                              color: AppColors.white,
                              semanticLabel: '已完成',
                            ),
                          )
                        : null,
                  ),
                ),
              ),

              // 内容
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (memo.isPinned) ...[
                          AppIcon(
                            AppIcons.heart,
                            size: 11,
                            color: AppColors.primary,
                            semanticLabel: '已置顶',
                          ),
                          const SizedBox(width: 4),
                        ],
                        Expanded(
                          child: Text(
                            memo.displayTitle,
                            style: AppTextStyles.bodyStrong.copyWith(
                              color: memo.isDone
                                  ? AppColors.textDisabled
                                  : AppColors.textPrimary,
                              decoration: memo.isDone
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    if (memo.preview.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        memo.preview,
                        style: AppTextStyles.caption.copyWith(
                          color: memo.isDone
                              ? AppColors.textDisabled
                              : AppColors.textSecondary,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    if (memo.hasReminder) ...[
                      const SizedBox(height: AppSpacing.xs),
                      _buildReminderBadge(),
                    ],
                  ],
                ),
              ),

              // 置顶按钮
              GestureDetector(
                onTap: onTogglePinned,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xxs),
                  child: AppIcon(
                    AppIcons.heart,
                    size: 14,
                    color: memo.isPinned
                        ? AppColors.primary
                        : AppColors.textDisabled,
                    semanticLabel: memo.isPinned ? '取消置顶' : '置顶',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReminderBadge() {
    final overdue = memo.isOverdue;
    final color = overdue ? AppColors.danger : AppColors.textTertiary;

    return Row(
      children: [
        AppIcon(
          AppIcons.bell,
          size: 11,
          color: color,
          semanticLabel: overdue ? '已过期' : '提醒',
        ),
        const SizedBox(width: 3),
        Text(
          _formatReminder(memo.remindAt!),
          style: AppTextStyles.label.copyWith(color: color),
        ),
        if (overdue) ...[
          const SizedBox(width: 4),
          Text(
            '已过期',
            style: AppTextStyles.label.copyWith(color: AppColors.danger),
          ),
        ],
      ],
    );
  }

  static String _formatReminder(DateTime at) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(at.year, at.month, at.day);
    final diff = target.difference(today).inDays;

    final time = '${at.hour.toString().padLeft(2, '0')}:'
        '${at.minute.toString().padLeft(2, '0')}';

    if (diff == 0) return '今天 $time';
    if (diff == 1) return '明天 $time';
    if (diff == -1) return '昨天 $time';

    if (diff > 1 && diff < 7) return '$diff 天后 $time';
    return DateFormat('M 月 d 日 $time').format(at);
  }
}
