/// 仿大厂风格的浮动提示（Toast / SnackBar）。
///
/// ═══════════════════════════════════════════════════════════════
///  为什么不用系统自带 SnackBar
/// ═══════════════════════════════════════════════════════════════
///
/// 用户反馈：「弹窗弹出来没有关闭按键，只在几秒后消失」。
///
/// Material 的 SnackBar 虽然可以设 duration，但：
/// · 没有关闭按钮（要自己加）
/// · 没有剩余时间提示
/// · 样式与全站设计语言不一致
///
/// 这个组件仿照大厂做法：
/// · 右上角有关闭叉号，点一下立刻消失
/// · 底部有一条倒计时进度条，直观显示还剩多久
/// · 悬浮在屏幕上方，不遮挡底部操作区
/// · 支持成功 / 失败 / 普通三种语义色
///
/// 用法：
/// ```dart
/// AppToast.show(context, '已保存');
/// AppToast.error(context, '保存失败');
/// ```
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/theme/app_text_styles.dart';
import 'app_icon.dart';

/// 提示的语义类型。
enum ToastKind {
  /// 普通信息。
  info,

  /// 成功。
  success,

  /// 失败。
  error,
}

/// 浮动提示。
class AppToast {
  const AppToast._();

  /// 当前显示的 OverlayEntry（保证同时只有一个）。
  static OverlayEntry? _current;
  static Timer? _timer;

  /// 显示一条提示。
  static void show(
    BuildContext context,
    String message, {
    ToastKind kind = ToastKind.info,
    Duration duration = const Duration(seconds: 3),
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    // 先清掉已有的，避免堆叠
    _dismiss();

    final entry = OverlayEntry(
      builder: (context) => _ToastWidget(
        message: message,
        kind: kind,
        duration: duration,
        onClose: _dismiss,
      ),
    );

    _current = entry;
    overlay.insert(entry);

    _timer = Timer(duration, _dismiss);
  }

  /// 显示成功提示。
  static void success(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 3),
  }) {
    show(context, message, kind: ToastKind.success, duration: duration);
  }

  /// 显示失败提示。
  static void error(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 4),
  }) {
    show(context, message, kind: ToastKind.error, duration: duration);
  }

  static void _dismiss() {
    _timer?.cancel();
    _timer = null;
    _current?.remove();
    _current = null;
  }
}

/// 提示本体。
class _ToastWidget extends StatefulWidget {
  const _ToastWidget({
    required this.message,
    required this.kind,
    required this.duration,
    required this.onClose,
  });

  final String message;
  final ToastKind kind;
  final Duration duration;
  final VoidCallback onClose;

  @override
  State<_ToastWidget> createState() => _ToastWidgetState();
}

class _ToastWidgetState extends State<_ToastWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _progress;

  @override
  void initState() {
    super.initState();
    // 进度条从 1 走到 0，直观显示剩余时间
    _progress = AnimationController(
      vsync: this,
      duration: widget.duration,
    )..forward();
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon) = switch (widget.kind) {
      ToastKind.success => (
          AppColors.primarySoft,
          AppColors.primary,
          AppIcons.shield,
        ),
      ToastKind.error => (
          AppColors.dangerSoft,
          AppColors.danger,
          AppIcons.bell,
        ),
      ToastKind.info => (
          AppColors.surface,
          AppColors.textPrimary,
          AppIcons.notebook,
        ),
    };

    return Positioned(
      top: MediaQuery.of(context).padding.top + AppSpacing.md,
      left: AppSpacing.lg,
      right: AppSpacing.lg,
      child: Material(
        color: Colors.transparent,
        child: Container(
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.hairline),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.xs,
                  AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    AppIcon(icon, size: 15, color: fg),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        widget.message,
                        style: AppTextStyles.caption.copyWith(
                          color: fg,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    // 关闭叉号 —— 用户点一下立刻消失
                    GestureDetector(
                      onTap: widget.onClose,
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.xs),
                        child: AppIcon(
                          AppIcons.close,
                          size: 14,
                          color: fg.withValues(alpha: 0.7),
                          semanticLabel: '关闭提示',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // 剩余时间进度条
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(AppRadius.md),
                ),
                child: AnimatedBuilder(
                  animation: _progress,
                  builder: (context, _) {
                    return LinearProgressIndicator(
                      value: 1.0 - _progress.value,
                      minHeight: 2,
                      backgroundColor: Colors.transparent,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        fg.withValues(alpha: 0.35),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
