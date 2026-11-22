/// Quill 附件 embed 的构建器：录音与文件。
///
/// 把 CustomBlockEmbed 的数据解析出来，渲染成 [AudioAttachmentCard]
/// 或 [FileAttachmentCard]。
///
/// 移除逻辑：点击卡片的删除按钮 → 从文档里删掉这个 embed 节点。
library;

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/theme/app_text_styles.dart';
import 'attachment_cards.dart';

/// 录音 embed 构建器。
class AudioEmbedBuilder extends quill.EmbedBuilder {
  /// 创建构建器。
  const AudioEmbedBuilder({
    required this.controller,
    this.onRemoveFile,
  });

  /// 文档控制器（移除节点时需要）。
  final quill.QuillController controller;

  /// 移除文件回调（删除磁盘上的文件）。
  final void Function(String path)? onRemoveFile;

  @override
  String get key => AttachmentEmbedType.audio;

  @override
  Widget build(
    BuildContext context,
    quill.EmbedContext embedContext,
  ) {
    final meta = AttachmentMeta.decode(embedContext.node.value.data);

    if (meta == null) {
      return _buildBroken('录音数据损坏');
    }

    return AudioAttachmentCard(
      meta: meta,
      onRemove: () {
        _removeEmbed(context, embedContext);
        onRemoveFile?.call(meta.path);
      },
    );
  }

  void _removeEmbed(BuildContext context, quill.EmbedContext ctx) {
    try {
      final offset = ctx.node.offset;
      final length = ctx.node.length;
      controller.document.delete(offset, length);
    } catch (e) {
      debugPrint('移除录音 embed 失败: $e');
    }
  }

  Widget _buildBroken(String message) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surfaceSunken,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Text(
          message,
          style: AppTextStyles.label.copyWith(
            color: AppColors.textTertiary,
          ),
        ),
      ),
    );
  }
}

/// 文件 embed 构建器。
class FileEmbedBuilder extends quill.EmbedBuilder {
  /// 创建构建器。
  const FileEmbedBuilder({
    required this.controller,
    this.onRemoveFile,
  });

  /// 文档控制器。
  final quill.QuillController controller;

  /// 移除文件回调。
  final void Function(String path)? onRemoveFile;

  @override
  String get key => AttachmentEmbedType.file;

  @override
  Widget build(
    BuildContext context,
    quill.EmbedContext embedContext,
  ) {
    final meta = AttachmentMeta.decode(embedContext.node.value.data);

    if (meta == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.surfaceSunken,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Text(
            '文件数据损坏',
            style: AppTextStyles.label.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
        ),
      );
    }

    return FileAttachmentCard(
      meta: meta,
      onRemove: () {
        try {
          controller.document.delete(
            embedContext.node.offset,
            embedContext.node.length,
          );
        } catch (e) {
          debugPrint('移除文件 embed 失败: $e');
        }
        onRemoveFile?.call(meta.path);
      },
    );
  }
}
