/// 日记编辑页。
///
/// 新建与编辑共用。加密日记与普通日记共用同一套 UI，
/// 区别只在传入的 repository 不同。
///
/// ═══════════════════════════════════════════════════════════════
///  设计参考（用户提供的笔记应用截图）
/// ═══════════════════════════════════════════════════════════════
///
/// · 顶部：返回箭头 + 撤销/重做 + 完成勾
/// · 日期作为小字标题显示在标题上方
/// · **标题用大字号**，正文用正文字号，两者视觉层级明显
/// · **心情选择横向排列**，不是一整排 chip 墙
/// · **底部固定工具栏**：清单 / 样式 / 图片 / 语音 / 手写
///   这一条是笔记类应用的标志性设计，让「还能做什么」一目了然
/// · 保存用右上角「完成」勾，而不是占一整行的按钮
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

  /// 正文输入框的焦点节点（供工具栏插入格式用）。
  final _contentFocus = FocusNode();

  /// 字数统计。
  int _charCount = 0;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.entry?.title ?? '');
    _contentController =
        TextEditingController(text: widget.entry?.content ?? '');
    _mood = widget.entry?.mood;
    _charCount = _contentController.text.length;

    _contentController.addListener(_onContentChanged);
  }

  void _onContentChanged() {
    final len = _contentController.text.length;
    if (len != _charCount) {
      setState(() => _charCount = len);
    }
  }

  @override
  void dispose() {
    _contentController.removeListener(_onContentChanged);
    _titleController.dispose();
    _contentController.dispose();
    _contentFocus.dispose();
    super.dispose();
  }

  bool get _isEditing => widget.entry != null;

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('yyyy 年 M 月 d 日 · EEEE', 'zh_CN');
    final date = widget.entry?.entryDate ?? DateTime.now();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: AppIconButton(
          assetPath: AppIcons.arrowLeft,
          semanticLabel: '返回',
          onPressed: _onBack,
        ),
        title: Text(
          _isEditing ? '编辑' : '写日记',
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
          // 保存：用勾号而非文字按钮，节省横向空间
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
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              children: [
                // 日期小标题
                Text(
                  dateFormat.format(date),
                  style: AppTextStyles.label.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // 标题（大字号）
                TextField(
                  controller: _titleController,
                  style: AppTextStyles.h2,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: '标题',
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
                  focusNode: _contentFocus,
                  style: AppTextStyles.body,
                  maxLines: null,
                  minLines: 10,
                  autofocus: !_isEditing,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: '今天发生了什么…',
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
                _buildMoodRow(),
              ],
            ),
          ),
          _buildBottomBar(),
        ],
      ),
    );
  }

  // ── 心情 ────────────────────────────────────────────────────

  /// 心情选择。
  ///
  /// 横向一排，选中项用品牌色底。
  /// 参考截图的分类色块风格，但不使用图标（项目禁用非 SVG 图标）。
  Widget _buildMoodRow() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              '今天心情',
              style: AppTextStyles.overline.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
            if (_mood != null) ...[
              const SizedBox(width: AppSpacing.xs),
              GestureDetector(
                onTap: () => setState(() => _mood = null),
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
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            for (final mood in DiaryMood.values)
              _MoodPill(
                mood: mood,
                selected: _mood == mood,
                onTap: () => setState(
                  () => _mood = _mood == mood ? null : mood,
                ),
              ),
          ],
        ),
      ],
    );
  }

  // ── 底部工具栏 ──────────────────────────────────────────────

  /// 底部工具栏。
  ///
  /// 参考截图的那一条：清单 / 样式 / 图片 / 语音 / 手写。
  ///
  /// **目前只实现了「清单」与「样式」**，图片/语音/手写
  /// 显示为不可用并附说明——宁可显示为灰色，
  /// 也不要点了没反应（那是更糟的体验）。
  Widget _buildBottomBar() {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.hairline)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 52,
          child: Row(
            children: [
              _ToolButton(
                icon: AppIcons.notebook,
                label: '清单',
                onTap: _insertChecklist,
              ),
              _ToolButton(
                icon: AppIcons.edit,
                label: '样式',
                onTap: () => _insertText('\n---\n'),
              ),
              _ToolButton(
                icon: AppIcons.image,
                label: '图片',
                enabled: false,
                hint: '暂不支持插入图片',
              ),
              _ToolButton(
                icon: AppIcons.bell,
                label: '语音',
                enabled: false,
                hint: '暂不支持语音录入',
              ),
              // 字数统计放最右
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.lg),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      '$_charCount 字',
                      style: AppTextStyles.label.copyWith(
                        color: AppColors.textDisabled,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 插入清单项。
  void _insertChecklist() {
    _insertText('\n- [ ] ');
  }

  /// 插入分隔线。
  void _insertText(String text) {
    final value = _contentController.value;
    final selection = value.selection;
    final offset = selection.isValid ? selection.baseOffset : value.text.length;

    final newText = value.text.replaceRange(offset, offset, text);
    _contentController.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: offset + text.length),
    );
    _contentFocus.requestFocus();
  }

  // ── 保存 / 删除 ─────────────────────────────────────────────

  Future<void> _onBack() async {
    final hasContent = _contentController.text.trim().isNotEmpty ||
        _titleController.text.trim().isNotEmpty;

    // 有内容且未保存时确认，避免误触丢失
    if (hasContent && !_saving) {
      final hasChanges = _isEditing
          ? _contentController.text != (widget.entry?.content ?? '') ||
              _titleController.text != (widget.entry?.title ?? '')
          : true;

      if (hasChanges) {
        final discard = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('放弃这篇日记？'),
            content: const Text('你写的内容还没有保存。'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('继续写'),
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
    }

    if (mounted) Navigator.of(context).maybePop();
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

      final now = DateTime.now();

      if (_isEditing) {
        await repo.update(
          widget.entry!.copyWith(
            title: _titleController.text.trim().isEmpty
                ? null
                : _titleController.text.trim(),
            content: content,
            mood: _mood,
            updatedAt: now,
          ),
        );
      } else {
        await repo.create(
          DiaryEntry(
            id: 0,
            entryDate: now,
            content: content,
            title: _titleController.text.trim().isEmpty
                ? null
                : _titleController.text.trim(),
            mood: _mood,
            createdAt: now,
            updatedAt: now,
          ),
        );
      }

      if (!mounted) return;
      Navigator.of(context).pop();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_isEditing ? '已保存' : '已保存')),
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

    if (confirmed != true || !mounted) return;

    try {
      final repo = widget.encrypted
          ? ref.read(encryptedDiaryRepositoryProvider)
          : ref.read(diaryRepositoryProvider);
      await repo.delete(widget.entry!.id);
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

/// 底部工具栏按钮。
class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.icon,
    required this.label,
    this.onTap,
    this.enabled = true,
    this.hint,
  });

  final String icon;
  final String label;
  final VoidCallback? onTap;
  final bool enabled;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final color =
        enabled ? AppColors.textSecondary : AppColors.textDisabled;

    return Expanded(
      child: InkWell(
        onTap: enabled
            ? onTap
            : () {
                if (hint != null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(hint!)),
                  );
                }
              },
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AppIcon(icon, size: 18, color: color, semanticLabel: label),
            const SizedBox(height: 2),
            Text(
              label,
              style: AppTextStyles.label.copyWith(
                color: color,
                fontSize: 9,
                letterSpacing: 0,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 心情胶囊。
class _MoodPill extends StatelessWidget {
  const _MoodPill({
    required this.mood,
    required this.selected,
    required this.onTap,
  });

  final DiaryMood mood;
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
            vertical: 6,
          ),
          child: Text(
            mood.label,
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
