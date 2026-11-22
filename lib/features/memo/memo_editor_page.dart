/// 备忘录编辑页。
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
import 'memo_providers.dart';

/// 备忘录编辑页。
class MemoEditorPage extends ConsumerStatefulWidget {
  /// 创建页面。
  const MemoEditorPage({super.key, this.memo});

  /// 要编辑的备忘录。为 null 表示新建。
  final Memo? memo;

  @override
  ConsumerState<MemoEditorPage> createState() => _MemoEditorPageState();
}

class _MemoEditorPageState extends ConsumerState<MemoEditorPage> {
  late final TextEditingController _titleController;
  late final TextEditingController _contentController;

  bool _isDone = false;
  bool _isPinned = false;
  DateTime? _remindAt;
  bool _saving = false;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.memo?.title ?? '');
    _contentController =
        TextEditingController(text: widget.memo?.content ?? '');
    _isDone = widget.memo?.isDone ?? false;
    _isPinned = widget.memo?.isPinned ?? false;
    _remindAt = widget.memo?.remindAt;

    _titleController.addListener(_markDirty);
    _contentController.addListener(_markDirty);
  }

  void _markDirty() {
    if (!_dirty) setState(() => _dirty = true);
  }

  @override
  void dispose() {
    _titleController.removeListener(_markDirty);
    _contentController.removeListener(_markDirty);
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  bool get _isEditing => widget.memo != null;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: AppIconButton(
          assetPath: AppIcons.arrowLeft,
          semanticLabel: '返回',
          onPressed: _onBack,
        ),
        title: Text(
          _isEditing ? '编辑' : '新建备忘录',
          style: AppTextStyles.bodyStrong,
        ),
        actions: [
          if (_isEditing)
            AppIconButton(
              assetPath: AppIcons.trash,
              semanticLabel: '删除',
              color: AppColors.danger,
              onPressed: _confirmDelete,
            ),
          if (_saving)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Center(
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else
            AppIconButton(
              assetPath: AppIcons.shield,
              semanticLabel: '保存',
              color: AppColors.primary,
              onPressed: _save,
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 完成/置顶
            Row(
              children: [
                _ToggleChip(
                  label: _isDone ? '已完成' : '标记完成',
                  active: _isDone,
                  icon: AppIcons.shield,
                  onTap: () => setState(() => _isDone = !_isDone),
                ),
                const SizedBox(width: AppSpacing.xs),
                _ToggleChip(
                  label: _isPinned ? '已置顶' : '置顶',
                  active: _isPinned,
                  icon: AppIcons.heart,
                  onTap: () => setState(() => _isPinned = !_isPinned),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),

            // 标题
            TextField(
              controller: _titleController,
              style: AppTextStyles.h2,
              decoration: InputDecoration(
                hintText: '标题（可留空）',
                hintStyle: AppTextStyles.h2.copyWith(
                  color: AppColors.textDisabled,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                filled: false,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),

            // 正文
            TextField(
              controller: _contentController,
              style: AppTextStyles.body,
              maxLines: null,
              minLines: 8,
              autofocus: !_isEditing,
              decoration: InputDecoration(
                hintText: '写点什么…',
                hintStyle: AppTextStyles.body.copyWith(
                  color: AppColors.textDisabled,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                filled: false,
              ),
            ),

            const SizedBox(height: AppSpacing.xl),
            _buildReminderSection(),
          ],
        ),
      ),
    );
  }

  /// 提醒设置。
  Widget _buildReminderSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              '提醒',
              style: AppTextStyles.overline.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
            if (_remindAt != null) ...[
              const SizedBox(width: AppSpacing.xs),
              GestureDetector(
                onTap: () => setState(() => _remindAt = null),
                child: Text(
                  '清除',
                  style: AppTextStyles.label.copyWith(
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        if (_remindAt == null)
          OutlinedButton.icon(
            onPressed: _pickDateTime,
            icon: const AppIcon(AppIcons.bell, size: 16),
            label: const Text('设置提醒时间'),
          )
        else
          InkWell(
            onTap: _pickDateTime,
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Row(
                children: [
                  AppIcon(
                    AppIcons.bell,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      DateFormat('yyyy 年 M 月 d 日 HH:mm')
                          .format(_remindAt!),
                      style: AppTextStyles.body,
                    ),
                  ),
                  AppIcon(
                    AppIcons.chevronRight,
                    size: 14,
                    color: AppColors.textTertiary,
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          '提醒会以系统通知发送。若收不到，'
          '请到「设置 → 权限与提醒」检查通知权限。',
          style: AppTextStyles.label.copyWith(
            color: AppColors.textTertiary,
          ),
        ),
      ],
    );
  }

  // ── 操作 ────────────────────────────────────────────────────

  Future<void> _pickDateTime() async {
    final now = DateTime.now();
    final initial = _remindAt ?? now.add(const Duration(hours: 1));

    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
      helpText: '选择提醒日期',
    );

    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
      helpText: '选择提醒时间',
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );

    if (time == null || !mounted) return;

    setState(() {
      _remindAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
      _dirty = true;
    });
  }

  Future<void> _onBack() async {
    if (_dirty && !_saving) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('放弃这条备忘录？'),
          content: const Text('你写的内容还没有保存。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('继续编辑'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.danger,
              ),
              child: const Text('放弃'),
            ),
          ],
        ),
      );
      if (discard != true) return;
    }

    if (mounted) Navigator.of(context).maybePop();
  }

  Future<void> _save() async {
    final content = _contentController.text.trim();
    final title = _titleController.text.trim();

    if (content.isEmpty && title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('内容不能为空')),
      );
      return;
    }

    setState(() => _saving = true);

    try {
      final repo = ref.read(memoRepositoryProvider);
      final now = DateTime.now();

      if (_isEditing) {
        await repo.update(
          widget.memo!.copyWith(
            title: title.isEmpty ? null : title,
            content: content,
            isDone: _isDone,
            isPinned: _isPinned,
            remindAt: _remindAt,
            clearRemindAt: _remindAt == null,
            updatedAt: now,
          ),
        );
      } else {
        await repo.create(
          Memo(
            id: 0,
            title: title.isEmpty ? null : title,
            content: content,
            isDone: _isDone,
            isPinned: _isPinned,
            remindAt: _remindAt,
            createdAt: now,
            updatedAt: now,
          ),
        );
      }

      if (!mounted) return;
      Navigator.of(context).pop();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('已保存')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('保存失败：$e')),
      );
    }
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除这条备忘录？'),
        content: const Text('删除后无法恢复。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('删除'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await ref.read(memoRepositoryProvider).delete(widget.memo!.id);
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('删除失败：$e')),
      );
    }
  }
}

/// 可切换的状态标签。
class _ToggleChip extends StatelessWidget {
  const _ToggleChip({
    required this.label,
    required this.active,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final bool active;
  final String icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? AppColors.primarySoft : AppColors.surfaceSunken,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: 6,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(
                icon,
                size: 12,
                color: active ? AppColors.primary : AppColors.textSecondary,
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: AppTextStyles.label.copyWith(
                  color:
                      active ? AppColors.primary : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
