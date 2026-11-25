/// 通用 UI 组件。
///
/// 这些组件被多个 feature 复用，因此放在 `shared/` 下。
/// 所有组件均遵循 `docs/07-UI设计规范.md` 的设计令牌，
/// 不含任何硬编码颜色、间距或 Material 图标。
library;

import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/theme/app_text_styles.dart';
import 'app_icon.dart';

/// 圆形头像。
///
/// 优先级：本地文件 > 远程 URL > 首字母占位。
///
/// **设计考虑**：远程加载失败时静默回退到字母占位，
/// 避免因一张头像加载失败导致列表出现错误的图标。
class AppAvatar extends StatelessWidget {
  /// 创建头像。
  const AppAvatar({
    required this.name,
    super.key,
    this.size = AppSizes.avatarSm,
    this.imagePath,
    this.imageUrl,
  });

  /// 用于生成占位首字母的名称。
  final String name;

  /// 尺寸。
  final double size;

  /// 本地文件路径。
  final String? imagePath;

  /// 远程 URL。
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        // 用浅灰底而非浅蓝底——浅蓝头像一多，整屏就发蓝，显廉价
        color: AppColors.surfaceSunken,
      ),
      clipBehavior: Clip.antiAlias,
      child: _buildContent(),
    );
  }

  Widget _buildContent() {
    // 本地文件优先（离线可用）
    if (imagePath != null && imagePath!.isNotEmpty) {
      return Image.file(
        File(imagePath!),
        fit: BoxFit.cover,
        // ═══════════════════════════════════════════════════
        //  必须降采样 —— 这是一个真实的性能缺陷
        // ═══════════════════════════════════════════════════
        //
        // 头像原图是 256px（用户选的照片甚至可能到 1024px），
        // 但列表里只显示 40dp。不设 cacheWidth 时 Flutter 会
        // **解码整张原图**再缩小，一张 1024×1024 的解码结果
        // 约占 4MB 内存。
        //
        // 列表里有几十个这样的头像时：
        //   · 内存暴涨，GC 频繁
        //   · 滚动时反复解码，明显掉帧
        //
        // cacheWidth 让引擎在解码阶段就缩到目标尺寸，
        // 内存占用降到几十 KB 级别。
        //
        // 乘 3 是因为高密度屏（3x）需要更大的物理像素才清晰。
        cacheWidth: (size * 3).toInt(),
        errorBuilder: (_, __, ___) => _buildInitial(),
      );
    }

    if (imageUrl != null && imageUrl!.isNotEmpty) {
      return Image.network(
        imageUrl!,
        fit: BoxFit.cover,
        // 缓存到内存，避免列表滚动时反复请求
        cacheWidth: (size * 3).toInt(),
        errorBuilder: (_, __, ___) => _buildInitial(),
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return _buildInitial();
        },
      );
    }

    return _buildInitial();
  }

  /// 首字母占位。
  ///
  /// 中文取第一个字，英文取首字母大写。
  /// 用中性灰而非品牌蓝——头像只是辅助信息，
  /// 不该抢走天数的视觉重心。
  Widget _buildInitial() {
    return Center(
      child: Text(
        _initialOf(name),
        style: TextStyle(
          fontSize: size * 0.38,
          fontWeight: FontWeight.w500,
          color: AppColors.textSecondary,
          height: 1,
        ),
      ),
    );
  }

  static String _initialOf(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '?';
    // 用 runes 而非 characters 包，避免额外依赖。
    final first = String.fromCharCode(trimmed.runes.first);
    return first.toUpperCase();
  }
}

/// 空态组件。
///
/// 设计规范要求空态包含四要素：
/// 插画、主文案、辅助文案、行动按钮。
class EmptyState extends StatelessWidget {
  /// 创建空态。
  const EmptyState({
    required this.iconPath,
    required this.title,
    required this.description,
    super.key,
    this.actionLabel,
    this.onAction,
  });

  /// 插画图标路径（SVG）。
  final String iconPath;

  /// 主文案。
  final String title;

  /// 辅助文案。
  final String description;

  /// 行动按钮文案。为空时不显示按钮。
  final String? actionLabel;

  /// 行动按钮回调。
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(
              iconPath,
              size: AppSizes.emptyIllustration,
              color: AppColors.primaryLight,
            ),
            const SizedBox(height: AppSpacing.xl),
            Text(
              title,
              style: AppTextStyles.h3,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              description,
              style: AppTextStyles.caption,
              textAlign: TextAlign.center,
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: AppSpacing.xl),
              SizedBox(
                width: 160,
                child: ElevatedButton(
                  onPressed: onAction,
                  child: Text(actionLabel!),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 加载态。
///
/// 使用极简的居中指示器，避免骨架屏的复杂度。
class LoadingState extends StatelessWidget {
  /// 创建加载态。
  const LoadingState({super.key, this.message = '加载中'});

  /// 提示文案。
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(message, style: AppTextStyles.caption),
        ],
      ),
    );
  }
}

/// 错误态。
///
/// 展示用户可理解的信息与重试按钮，
/// **不展示技术细节**（异常堆栈只写日志）。
class ErrorState extends StatelessWidget {
  /// 创建错误态。
  const ErrorState({
    required this.message,
    super.key,
    this.onRetry,
  });

  /// 面向用户的错误描述。
  final String message;

  /// 重试回调。
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message,
              style: AppTextStyles.body,
              textAlign: TextAlign.center,
            ),
            if (onRetry != null) ...[
              const SizedBox(height: AppSpacing.lg),
              OutlinedButton(
                onPressed: onRetry,
                child: const Text('重试'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 分组标题。
class SectionHeader extends StatelessWidget {
  /// 创建分组标题。
  const SectionHeader(this.title, {super.key, this.trailing});

  /// 标题文案。
  final String title;

  /// 右侧附加内容。
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        left: AppSpacing.lg,
        right: AppSpacing.lg,
        top: AppSpacing.xl,
        bottom: AppSpacing.md,
      ),
      child: Row(
        children: [
          Expanded(child: Text(title, style: AppTextStyles.caption)),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}
