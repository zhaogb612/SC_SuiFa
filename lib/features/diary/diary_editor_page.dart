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

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/theme/app_text_styles.dart';
import '../../data/services/attachment_service.dart';
import '../../data/services/diary_image_service.dart';
import '../../domain/models/diary_entry.dart';
import '../../shared/widgets/app_icon.dart';
import '../../shared/widgets/app_toast.dart';
import '../../shared/widgets/app_widgets.dart';
import 'diary_providers.dart';
import 'widgets/attachment_cards.dart';
import 'widgets/attachment_embed_builders.dart';
import 'widgets/local_image_embed_builder.dart';

/// 附件服务 Provider。
final attachmentServiceProvider = Provider<AttachmentService>((ref) {
  return AttachmentService();
});

/// 日记图片服务 Provider。
final diaryImageServiceProvider = Provider<DiaryImageService>((ref) {
  return DiaryImageService();
});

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
  /// 优先用 Delta（保留样式与附件卡片）；没有则把纯文本作为普通段落载入。
  /// **不做任何 Markdown 解析**——用户当初打的是什么就是什么。
  quill.Document _loadDocument() {
    final entry = widget.entry;
    if (entry == null) return quill.Document();

    final raw = entry.contentDelta;
    if (raw != null && raw.isNotEmpty) {
      try {
        return quill.Document.fromJson(jsonDecode(raw) as List);
      } catch (e, st) {
        // Delta 损坏 → 回退到纯文本，不让用户丢内容。
        // 以前这里是静默 catch，出了问题完全看不出来。
        debugPrint('载入 Delta 失败，回退纯文本: $e');
        debugPrintStack(stackTrace: st);
      }
    }

    final doc = quill.Document();
    if (entry.content.isNotEmpty) {
      // ⚠️ 纯文本里的 U+FFFC 是附件 embed 留下的占位符。
      // 直接插进去用户看到的就是「乱码」——
      // 所以在回退时把它替换成可读的提示文字。
      final cleaned = entry.content.replaceAll('\uFFFC', '［附件］');
      doc.insert(0, cleaned);
    }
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
                    config: quill.QuillEditorConfig(
                      padding: EdgeInsets.zero,
                      placeholder: '今天发生了什么…',
                      // ⚠️ 关键：不创建内部滚动视图，
                      // 否则与外层 SingleChildScrollView 嵌套会红屏
                      scrollable: false,
                      autoFocus: false,
                      // ═══════════════════════════════════════════
                      //  点中附件卡片时不移动光标、不弹工具栏
                      // ═══════════════════════════════════════════
                      //
                      // 用户反馈：「点击卡片会出现编辑光标和菜单」。
                      //
                      // Quill 在 onSingleTapUp 里有约定：
                      // onTapUp 返回 true 就直接 return，
                      // 不再 hideToolbar、不移动光标
                      // （见 flutter_quill editor.dart:516-520）。
                      onTapUp: _handleEditorTapUp,
                      // 自定义图片渲染：本机的 WebP 用 Image.file 显示，
                      // 缺文件时给一个占位而不是崩溃
                      embedBuilders: [
                        LocalImageEmbedBuilder(
                          onTap: _previewImage,
                        ),
                        AudioEmbedBuilder(
                          controller: _quillController,
                          onRemoveFile: _deleteAttachmentFile,
                        ),
                        FileEmbedBuilder(
                          controller: _quillController,
                          onRemoveFile: _deleteAttachmentFile,
                        ),
                      ],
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
          if (_recording) _buildRecordingBanner(),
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
                active: _isChecklistActive,
                onTap: _insertChecklistItem,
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
                onTap: _insertImage,
                busy: _insertingImage,
              ),
              _ToolButton(
                icon: AppIcons.camera,
                label: '录音',
                active: _recording,
                onTap: _toggleRecording,
              ),
              _ToolButton(
                icon: AppIcons.fileImport,
                label: '导入文件',
                onTap: _importDocument,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 当前段落是否是未勾选的清单项。
  bool get _isChecklistActive {
    final sel = _quillController.selection;
    if (!sel.isValid) return false;
    try {
      final style = _quillController.document
          .collectStyle(sel.start, 0)
          .attributes;
      return style.containsKey(quill.Attribute.unchecked.key) ||
          style.containsKey(quill.Attribute.checked.key);
    } catch (_) {
      return false;
    }
  }

  /// 插入一个**真正可勾选的圆形复选框**。
  ///
  /// ═══════════════════════════════════════════════════════════
  ///  为什么不用 `- [ ] ` markdown 文本
  /// ═══════════════════════════════════════════════════════════
  ///
  /// 之前这个按钮插入的是字面量 `- [ ] `，
  /// 用户看到的是一串符号，还得自己敲。
  ///
  /// 现在改用 Quill 的 [Attribute.unchecked] 块属性：
  /// 编辑器会直接渲染成**圆形复选框**，点一下就变勾选。
  /// 用户完全不需要知道背后是什么格式。
  void _insertChecklistItem() {
    final sel = _quillController.selection;
    final doc = _quillController.document;

    // 光标位置：无效时落在文末
    var index = sel.isValid ? sel.start : doc.length - 1;
    if (index < 0) index = 0;

    // 若当前行已有内容，先换行再套用清单样式
    final lineText = _currentLineText(index);

    if (lineText.isNotEmpty) {
      doc.insert(index + lineText.length, '\n');
      index = index + lineText.length;
    }

    // 套用「未勾选」属性到该行
    _quillController.formatSelection(quill.Attribute.unchecked);
    _quillController.updateSelection(
      TextSelection.collapsed(offset: index + 1),
      quill.ChangeSource.local,
    );

    // 主动收起键盘区域之外的焦点问题
    _editorFocus.requestFocus();
  }

  /// 取光标所在行的文本。
  String _currentLineText(int index) {
    try {
      final node = _quillController.document.queryChild(index).node;
      return node?.toPlainText().trimRight() ?? '';
    } catch (_) {
      return '';
    }
  }

  /// 插入纯文本（保留给其他用途）。
  /// 录音中的提示条。
  ///
  /// 显示已录时长与停止/取消按钮，让用户明确知道正在录音。
  Widget _buildRecordingBanner() {
    final mm = _recordElapsed.inMinutes.toString().padLeft(2, '0');
    final ss = (_recordElapsed.inSeconds % 60).toString().padLeft(2, '0');
    final label = '正在录音 ' + mm + ':' + ss;

    return Container(
      color: AppColors.dangerSoft,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.danger,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            label,
            style: AppTextStyles.caption.copyWith(
              color: AppColors.danger,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          TextButton(
            onPressed: () async {
              await ref.read(attachmentServiceProvider).cancelRecording();
              if (!mounted) return;
              _recordTimer?.cancel();
              setState(() {
                _recording = false;
                _recordElapsed = Duration.zero;
              });
            },
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
              ),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              '取消',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.danger,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          TextButton(
            onPressed: _toggleRecording,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
              ),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              '完成',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 从磁盘删除被移除的附件文件。
  ///
  /// 只在用户点卡片上的删除按钮时调用——
  /// 单纯从文档里删掉 embed 而文件还留着，会攒下垃圾。
  Future<void> _deleteAttachmentFile(String path) async {
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (e) {
      debugPrint('删除附件文件失败: $e');
    }
  }

  /// 处理编辑器内的点击。
  ///
  /// 返回 **true** 表示「这次点击我处理了，别动光标」，
  /// Quill 会直接 return，不隐藏工具栏、不改变选区。
  ///
  /// 返回 false 走正常编辑流程。
  ///
  /// ═══════════════════════════════════════════════════════
  ///  为什么需要
  /// ═══════════════════════════════════════════════════════
  ///
  /// 附件卡片（录音/文件）是嵌入在文档里的 block embed。
  /// 用户点卡片上的播放按钮时，点击会同时被编辑器捕获，
  /// 光标落到卡片上，于是浮出复制/粘贴/编辑菜单，
  /// 键盘也会弹出来——这完全不是用户想要的。
  ///
  /// 这里判断点击位置是否落在某个附件 embed 的范围内，
  /// 是则拦下，交给卡片内部的手势处理。
  bool _handleEditorTapUp(
    TapUpDetails details,
    TextPosition Function(Offset offset) getPositionForOffset,
  ) {
    try {
      final position = getPositionForOffset(details.localPosition);
      final node = _quillController.document
          .queryChild(position.offset)
          .node;

      // 该节点是否是附件 embed
      //
      // Embed.value 的类型就是 Embeddable，无需再判空
      if (node is quill.Embed) {
        final type = node.value.type;
        if (type == AttachmentEmbedType.audio ||
            type == AttachmentEmbedType.file ||
            type == quill.BlockEmbed.imageType) {
          // 拦下：不移动光标，不弹工具栏
          return true;
        }
      }
      return false;
    } catch (_) {
      // 查询失败就走正常编辑流程，不影响打字
      return false;
    }
  }
  /// 插入一个块级 embed（录音卡片、文件卡片）。
  void _insertEmbed(quill.Embeddable embed) {
    final sel = _quillController.selection;
    final doc = _quillController.document;
    final index = sel.isValid ? sel.start : doc.length - 1;
    final safeIndex = index < 0 ? 0 : index;

    doc.insert(safeIndex, embed);
    // embed 是块级元素，后面补换行让光标能落下一行
    doc.insert(safeIndex + 1, '\n');

    _quillController.updateSelection(
      TextSelection.collapsed(offset: safeIndex + 2),
      quill.ChangeSource.local,
    );
    _editorFocus.requestFocus();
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

  // ── 图片 ────────────────────────────────────────────────────

  /// 是否正在处理图片（压缩中）。
  bool _insertingImage = false;

  /// 当前文档引用的所有本地图片路径（保存时用于登记）。
  final Set<String> _referencedImages = {};

  /// 从相册选图，转 WebP 后插入正文。
  Future<void> _insertImage() async {
    if (_insertingImage) return;

    setState(() => _insertingImage = true);

    try {
      final result = await ref.read(diaryImageServiceProvider).pickAndConvert();

      if (!mounted) return;

      switch (result) {
        case ImagePickSuccess(:final path):
          _insertImageEmbed(path);
          _referencedImages.add(path);
          AppToast.show(context, '已插入图片');

        case ImagePickFailure(:final message):
          await showDialog<void>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('插入图片失败'),
              content: Text(message),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('知道了'),
                ),
              ],
            ),
          );

        case ImagePickCancelled():
          // 用户取消，不提示
          break;
      }
    } finally {
      if (mounted) setState(() => _insertingImage = false);
    }
  }

  /// 在光标处插入图片 embed。
  ///
  /// Quill 的 [BlockEmbed.image] 需要一个字符串标识。
  /// 这里存**绝对路径**，配合自定义 EmbedBuilder 用 Image.file 渲染。
  void _insertImageEmbed(String path) {
    final sel = _quillController.selection;
    final doc = _quillController.document;
    final index = sel.isValid ? sel.start : doc.length - 1;

    doc.insert(index, quill.BlockEmbed.image(path));
    // 图片是块级元素，后面补一个换行让光标能落到下一行
    doc.insert(index + 1, '\n');

    _quillController.updateSelection(
      TextSelection.collapsed(offset: index + 2),
      quill.ChangeSource.local,
    );
    _editorFocus.requestFocus();
  }

  /// 点图片全屏预览。
  Future<void> _previewImage(String path) async {
    await showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(8),
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                maxScale: 4,
                child: Image.file(
                  File(path),
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Padding(
                    padding: EdgeInsets.all(32),
                    child: Text(
                      '图片文件不存在',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 0,
              top: 0,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }
  // ── 录音 ────────────────────────────────────────────────────

  /// 录音状态。
  bool _recording = false;
  Timer? _recordTimer;
  Duration _recordElapsed = Duration.zero;

  /// 开始 / 停止录音。
  Future<void> _toggleRecording() async {
    final service = ref.read(attachmentServiceProvider);

    if (_recording) {
      // 停止录音
      _recordTimer?.cancel();
      final path = await service.stopRecording();

      if (!mounted) return;
      setState(() {
        _recording = false;
        _recordElapsed = Duration.zero;
      });

      if (path == null) {
        AppToast.show(context, '没有录到有效音频');
        return;
      }

      // 在正文插入一条录音引用
      _insertRecordingReference(path);
      return;
    }

    // 开始录音
    final error = await service.startRecording();
    if (!mounted) return;

    if (error != null) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('无法开始录音'),
          content: Text(error),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('知道了'),
            ),
          ],
        ),
      );
      return;
    }

    setState(() {
      _recording = true;
      _recordElapsed = Duration.zero;
    });

    _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _recordElapsed += const Duration(seconds: 1));
    });
  }

  /// 把录音路径写入正文。
  ///
  /// 写成一行带标记的文本，便于导出后仍能看出这里有一段录音。
  /// 插入一段**可播放的录音卡片**。
  ///
  /// 早期版本插入的是一行纯文本 `🎙 录音附件 rec.m4a 12s`，
  /// 用户反馈「播放不了，也删不掉」。
  ///
  /// 现在用 CustomBlockEmbed 渲染成带进度条和播放按钮的卡片。
  void _insertRecordingReference(String path) {
    final name = path.split('/').last.split('\\').last;
    final meta = AttachmentMeta(
      path: path,
      name: name,
      seconds: _recordElapsed.inSeconds,
    );

    final embed = quill.CustomBlockEmbed(
      AttachmentEmbedType.audio,
      meta.encode(AttachmentEmbedType.audio),
    );

    _insertEmbed(embed);

    if (!mounted) return;
    AppToast.show(context, '已插入录音');
  }

  // ── 文档导入 ────────────────────────────────────────────────

  /// 从手机选一个文件，插入成**可点击打开的文件卡片**。
  ///
  /// 早期版本把文件内容整段复制进正文，用户反馈
  /// 「不是呈现一个文件，而是把内容全复制上来」。
  ///
  /// 现在只插入一个卡片，点击时用系统应用打开原文件。
  Future<void> _importDocument() async {
    try {
      final result =
          await ref.read(attachmentServiceProvider).pickDocument();

      if (!mounted) return;
      if (result == null) return; // 用户取消

      final meta = AttachmentMeta(
        path: result.savedPath,
        name: result.fileName,
        size: result.size,
      );

      final embed = quill.CustomBlockEmbed(
        AttachmentEmbedType.file,
        meta.encode(AttachmentEmbedType.file),
      );

      _insertEmbed(embed);

      if (!mounted) return;
      AppToast.show(context, '已添加「${result.fileName}」');
    } catch (e) {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('导入失败'),
          content: Text('$e'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('知道了'),
            ),
          ],
        ),
      );
    }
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
      AppToast.show(context, '内容不能为空');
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

      AppToast.show(context, '已保存');
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      AppToast.show(context, '保存失败：$e');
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
      AppToast.show(context, '删除失败：$e');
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
    this.busy = false,
    this.hint,
  });

  final String icon;
  final String label;
  final VoidCallback? onTap;
  final bool enabled;
  final bool active;

  /// 是否正在处理（显示加载指示）。
  final bool busy;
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
                  AppToast.show(context, hint!);
                }
              },
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (busy)
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.primary,
                ),
              )
            else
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
