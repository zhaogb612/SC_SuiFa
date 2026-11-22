/// Quill 图片 embed 的本地渲染器。
///
/// ═══════════════════════════════════════════════════════════════
///  为什么需要自定义
/// ═══════════════════════════════════════════════════════════════
///
/// Quill 默认的图片 embed 用 `Image.network` 渲染，
/// 只适合 http(s) URL。我们的图片是**本地文件路径**，
/// 用默认渲染器会一直显示加载失败。
///
/// 这个 builder 做三件事：
/// · 本地路径 → `Image.file` 渲染
/// · 文件不存在时显示占位说明，而不是红色错误块
/// · 点击放大预览（交给外部回调）
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/app_icon.dart';

/// 本地图片 embed 构建器。
class LocalImageEmbedBuilder extends quill.EmbedBuilder {
  /// 创建构建器。
  const LocalImageEmbedBuilder({this.onTap});

  /// 点击回调（传入图片路径）。
  final void Function(String path)? onTap;

  @override
  String get key => quill.BlockEmbed.imageType;

  @override
  Widget build(
    BuildContext context,
    quill.EmbedContext embedContext,
  ) {
    final data = embedContext.node.value.data;
    final path = data is String ? data : '';

    if (path.isEmpty) {
      return _buildMissing('图片路径为空');
    }

    final file = File(path);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: GestureDetector(
        onTap: () => onTap?.call(path),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Image.file(
            file,
            // 宽度占满，高度自适应
            width: double.infinity,
            fit: BoxFit.fitWidth,
            // 文件缺失/损坏时给友好占位，不要红屏
            errorBuilder: (_, __, ___) => _buildMissing('图片文件不存在'),
            // 加载期间显示浅灰底
            frameBuilder: (context, child, frame, syncLoaded) {
              if (syncLoaded || frame != null) return child;
              return Container(
                height: 120,
                color: AppColors.surfaceSunken,
                child: const Center(
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  /// 文件缺失时的占位。
  Widget _buildMissing(String message) {
    return Container(
      height: 100,
      decoration: BoxDecoration(
        color: AppColors.surfaceSunken,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(
              AppIcons.image,
              size: 22,
              color: AppColors.textDisabled,
              semanticLabel: '图片缺失',
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              message,
              style: AppTextStyles.label.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
