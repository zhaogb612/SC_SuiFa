/// 日记编辑页。
///
/// 新建与编辑共用。加密日记与普通日记共用同一套 UI，
/// 区别只在传入的 repository 不同。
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
import 'diary_providers.dart';

/// 日记编辑页。
class DiaryEditorPage extends ConsumerStatefulWidget {
  /// 创建页面。
  const DiaryEditorPage({
    super.key,
    this.entry,
    this.encrypted = false,
  });

  /// 要编辑的日记。为 null 表示新建。
  final DiaryEntry? entry;

  /// 是否属于加密日记。
  final bool encrypted;

  @override
  ConsumerState<DiaryEditorPage> createState() => _DiaryEditorPageState();
}

class _DiaryEditorPageState extends ConsumerState<DiaryEditorPage> {
  late final TextEditingController _titleController;
  late final TextEditingController _contentController;

  DiaryMood? _mood;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.entry?.title ?? '');
    _contentController =
        TextEditingController(text: widget.entry?.content ?? '');
    _mood = widget.entry?.mood;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.entry != null;
    final dateFormat = DateFormat('yyyy 年 M 月 d 日', 'zh_CN');

    return Scaffold(
      appBar: AppBar(
        leading: AppIconButton(
          assetPath: AppIcons.arrowLeft,
          semanticLabel: '返回',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(
          dateFormat.format(widget.entry?.entryDate ?? DateTime.now()),
          style: AppTextStyles.bodyStrong,
        ),
        actions: [
          if (isEditing)
            AppIconButton(
              assetPath: AppIcons.trash,
              semanticLabel: '删除',
              color: AppColors.danger,
              onPressed: _confirmDelete,
            ),
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: TextButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? '保存中' : '保存'),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          TextField(
            controller: _titleController,
            style: AppTextStyles.h3,
            decoration: const InputDecoration(
              hintText: '标题（可选）',
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: EdgeInsets.zero,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _contentController,
            style: AppTextStyles.body,
            maxLines: null,
            minLines: 12,
            autofocus: !isEditing,
            decoration: const InputDecoration(
              hintText: '今天发生了什么…',
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: EdgeInsets.zero,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Text('心情', style: AppTextStyles.caption),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              for (final mood in DiaryMood.values)
                _MoodChip(
                  mood: mood,
                  selected: _mood == mood,
                  onTap: () => setState(
                    () => _mood = _mood == mood ? null : mood,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxl),
        ],
      ),
    );
  }

  Future<void> _save() async {
    final content = _contentController.text.trim();
    if (content.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('内容不能为空')),
      );
      return;
    }

    setState(() => _saving = true);

    try {
      final repo = widget.encrypted
          ? ref.read(encryptedDiaryRepositoryProvider)
          : ref.read(diaryRepositoryProvider);

      final title = _titleController.text.trim();

      if (widget.entry != null) {
        await repo.update(
          widget.entry!.copyWith(
            title: title.isEmpty ? null : title,
            content: content,
            mood: _mood,
          ),
        );
      } else {
        final now = DateTime.now();
        await repo.create(
          DiaryEntry(
            id: 0,
            entryDate: DateTime(now.year, now.month, now.day),
            title: title.isEmpty ? null : title,
            content: content,
            mood: _mood,
            encrypted: widget.encrypted,
            createdAt: now,
            updatedAt: now,
          ),
        );
      }

      if (!mounted) return;
      Navigator.of(context).pop();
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
        title: const Text('删除这篇日记？'),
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

    if (confirmed != true) return;

    final repo = widget.encrypted
        ? ref.read(encryptedDiaryRepositoryProvider)
        : ref.read(diaryRepositoryProvider);
    await repo.delete(widget.entry!.id);

    if (!mounted) return;
    Navigator.of(context).pop();
  }
}

/// 心情标签。
class _MoodChip extends StatelessWidget {
  const _MoodChip({
    required this.mood,
    required this.selected,
    required this.onTap,
  });

  final DiaryMood mood;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.full),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryLight : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.full),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.divider,
          ),
        ),
        child: Text(
          mood.label,
          style: AppTextStyles.label.copyWith(
            color: selected ? AppColors.primary : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
