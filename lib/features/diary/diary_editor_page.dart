/// 日记编辑页（富文本）。
///
/// ═══════════════════════════════════════════════════════════════
///  设计原则：所见即所得，不要用户敲语法
/// ═══════════════════════════════════════════════════════════════
///
/// 用户明确说过「可能是电脑小白，不会用 markdown」。
/// 所以绝不能让用户看到 `**加粗**` 这类标记——点按钮就生效。
///
/// ═══════════════════════════════════════════════════════════════
///  ⚠️ 两个必须遵守的约束（都曾导致真机红屏）
/// ═══════════════════════════════════════════════════════════════
///
/// 1. **app.dart 必须注册 FlutterQuillLocalizations**
///    否则抛 MissingFlutterQuillLocalizationException，
///    编辑器变成 ErrorWidget。
///
/// 2. **QuillEditor 必须设 scrollable: false**
///    Quill 默认自带滚动视图（内部 Viewport）。若外面又套
///    ListView/SingleChildScrollView，会报：
///      RenderViewport expected a child of type RenderSliver
///    scrollable: false 让它不创建内部滚动，完全由外层控制。
///
/// 这两点都有测试守护（test/features/diary_editor_test.dart）。
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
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
  late final quill.QuillController _quillController;
  final _editorFocus = FocusNode();

  DiaryMood? _mood;
  bool _saving = false;
  bool _dirty = false;
  bool _showToolbar = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.entry?.title ?? '');
    _mood = widget.entry?.mood;

    _quillController = quill.QuillController(
      document: _loadDocument(),
      selection: const TextSelection.collapsed(offset: 0),
    );

    _quillController.addListener(_markDirty);
    _titleController.addListener(_markDirty);
  }

  /// 载入文档。
  ///
  /// 优先用 Delta（保留样式）；没有则把纯文本作为普通段落载入。
  /// **不做任何 Markdown 解析**——用户当初打的是什么就是什么。
  quill.Document _loadDocument() {
    final entry = widget.entry;
    if (entry == null) return quill.Document();

    final raw = entry.contentDelta;
    if (raw != null && raw.isNotEmpty) {
      try {
        return quill.Document.fromJson(jsonDecode(raw) as List);
      } catch (_) {
        // Delta 损坏 → 回退到纯文本，不让用户丢内容
      }
    }

    final doc = quill.Document();
    if (entry.content.isNotEmpty) doc.insert(0, entry.content);
    return doc;
  }

  void _markDirty() {
    if (!_dirty) setState(() => _dirty = true);
  }

  @override
  void dispose() {
    _quillController.removeListener(_markDirty);
    _titleController.removeListener(_markDirty);
    _titleController.dispose();
    _quillController.dispose();
    _editorFocus.dispose();
    super.dispose();
  }

  bool get _isEditing => widget.entry != null;

  @override
  Widget build(BuildContext context) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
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
          // ── 正文区 ────────────────────────────────────────
          //
          // 整页只有一个滚动容器（SingleChildScrollView）。
          // QuillEditor 设 scrollable: false，不创建自己的滚动。
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _formatDate(date),
                    style: AppTextStyles.label.copyWith(
                      color: AppColors.textTertiary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // 标题
                  TextField(
                    controller: _titleController,
                    style: AppTextStyles.h2,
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

                  // 富文本正文
                  quill.QuillEditor.basic(
                    controller: _quillController,
                    focusNode: _editorFocus,
                    config: const quill.QuillEditorConfig(
                      padding: EdgeInsets.zero,
                      placeholder: '今天发生了什么…',
                      // ⚠️ 关键：不创建内部滚动视图，
                      // 否则与外层 SingleChildScrollView 嵌套会红屏
                      scrollable: false,
                      autoFocus: false,
                    ),
                  ),

                  const SizedBox(height: AppSpacing.xl),
                  _buildMoodRow(),
                  const SizedBox(height: AppSpacing.xxl),
                ],
              ),
            ),
          ),

          // ── 底部工具栏 ────────────────────────────────────
          if (_showToolbar) _buildFormatToolbar(),
          _buildBottomBar(),
        ],
      ),
    );
  }

  /// 日期格式化（带兜底）。
  static String _formatDate(DateTime date) {
    try {
      return DateFormat('yyyy 年 M 月 d 日 · EEEE', 'zh_CN').format(date);
    } catch (_) {
      const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
      return '${date.year} 年 ${date.month} 月 ${date.day} 日 · '
          '周${weekdays[date.weekday - 1]}';
    }
  }

  // ── 心情 ────────────────────────────────────────────────────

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

  // ── 格式工具栏 ──────────────────────────────────────────────

  /// 格式工具栏（点「样式」弹出，参考笔记应用的做法）。
  Widget _buildFormatToolbar() {
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: AppColors.surfaceSunken,
        border: Border(top: BorderSide(color: AppColors.hairline)),
      ),
      child: quill.QuillSimpleToolbar(
        controller: _quillController,
        config: const quill.QuillSimpleToolbarConfig(
          // 只保留普通人一眼能懂的按钮。
          // 代码块、上下标、字体系列这些太专业，全部关掉。
          showBoldButton: true,
          showItalicButton: true,
          showUnderLineButton: true,
          showFontSize: true,
          showColorButton: true,
          showListNumbers: true,
          showListBullets: true,
          showListCheck: true,
          showAlignmentButtons: true,
          showUndo: true,
          showRedo: true,
          showHeaderStyle: true,
          showStrikeThrough: false,
          showBackgroundColorButton: false,
          showCodeBlock: false,
          showQuote: false,
          showIndent: false,
          showClearFormat: false,
          showSubscript: false,
          showSuperscript: false,
          showLink: false,
          showSearchButton: false,
          showInlineCode: false,
          showFontFamily: false,
          showSmallButton: false,
          showDividers: false,
          multiRowsDisplay: false,
        ),
      ),
    );
  }

  /// 底部工具栏。
  Widget _buildBottomBar() {
    return Container(
      decoration: BoxDecoration(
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
                onTap: () => _insertText('\n- [ ] '),
              ),
              _ToolButton(
                icon: AppIcons.edit,
                label: '样式',
                active: _showToolbar,
                onTap: () =>
                    setState(() => _showToolbar = !_showToolbar),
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
            ],
          ),
        ),
      ),
    );
  }

  void _insertText(String text) {
    final value = _quillController.document.toPlainText();
    final selection = _quillController.selection;
    final offset =
        selection.isValid ? selection.baseOffset : value.length;

    _quillController.document.insert(offset, text);
    _quillController.updateSelection(
      TextSelection.collapsed(offset: offset + text.length),
      quill.ChangeSource.local,
    );
    _editorFocus.requestFocus();
  }

  // ── 保存 / 删除 ─────────────────────────────────────────────

  Future<void> _onBack() async {
    if (_dirty && !_saving) {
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

    if (mounted) Navigator.of(context).maybePop();
  }

  Future<void> _save() async {
    final plain = _quillController.document.toPlainText().trim();
    if (plain.isEmpty) {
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
      final deltaJson =
          jsonEncode(_quillController.document.toDelta().toJson());

      if (_isEditing) {
        await repo.update(
          widget.entry!.copyWith(
            title: _titleController.text.trim().isEmpty
                ? null
                : _titleController.text.trim(),
            content: plain,
            contentDelta: deltaJson,
            mood: _mood,
            updatedAt: now,
          ),
        );
      } else {
        await repo.create(
          DiaryEntry(
            id: 0,
            entryDate: now,
            content: plain,
            contentDelta: deltaJson,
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
    this.active = false,
    this.hint,
  });

  final String icon;
  final String label;
  final VoidCallback? onTap;
  final bool enabled;
  final bool active;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
    final color = !enabled
        ? AppColors.textDisabled
        : (active ? AppColors.primary : AppColors.textSecondary);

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
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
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
