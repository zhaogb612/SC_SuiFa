/// 聚光灯式引导组件（Spotlight Guide）。
///
/// ═══════════════════════════════════════════════════════════════
///  这是什么
/// ═══════════════════════════════════════════════════════════════
///
/// 参考淘宝、微信、Notion 首次使用的做法：
/// 真实界面已经渲染出来，用半透明遮罩把聚光灯打在**真实控件**上，
/// 配合指向该控件的说明气泡，逐步引导用户完成第一次操作。
///
/// 与「三页文字 + 图标」的区别：那个是**说明书**，
/// 这个是**手把手教学**——用户真的点了那个按钮。
///
/// ═══════════════════════════════════════════════════════════════
///  实现要点
/// ═══════════════════════════════════════════════════════════════
///
/// · 遮罩：CustomPainter 画全屏半透明，用 Path.combine(difference)
///   在目标控件位置挖一个圆角矩形洞
/// · 定位：用 GlobalKey + RenderBox.localToGlobal 拿真实坐标
/// · 气泡：根据控件位置自动判断放上方还是下方，避免超出屏幕
/// · 动画：孔洞与气泡位置用隐式动画平滑过渡（280ms easeOutCubic）
/// · 防误触：遮罩拦截所有点击，只有气泡内按钮可点
///
/// ═══════════════════════════════════════════════════════════════
///  用法
/// ═══════════════════════════════════════════════════════════════
///
/// ```dart
/// SpotlightGuide(
///   steps: [
///     GuideStep(
///       targetKey: _addButtonKey,
///       title: '从这里开始',
///       body: '点一下添加第一个人',
///     ),
///     // ...
///   ],
///   onComplete: () => ...,
/// )
/// ```
///
/// 目标控件必须在同一棵 Widget 树里，且已完成布局。
library;

import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/theme/app_text_styles.dart';

/// 一步引导。
class GuideStep {
  /// 创建一步。
  const GuideStep({
    required this.targetKey,
    required this.title,
    required this.body,
    this.stepLabel,
    this.preferredAnchor = GuideAnchor.auto,
  });

  /// 指向真实控件的 key。
  final GlobalKey targetKey;

  /// 标题。
  final String title;

  /// 说明文字。
  final String body;

  /// 步骤标签（如「第 1 步 / 共 4 步」）。
  final String? stepLabel;

  /// 气泡优先位置。
  final GuideAnchor preferredAnchor;
}

/// 气泡相对目标控件的位置。
enum GuideAnchor {
  /// 自动判断。
  auto,

  /// 在控件上方。
  above,

  /// 在控件下方。
  below,
}

/// 聚光灯引导。
///
/// 用 [Overlay] 或直接包裹在 Stack 中皆可。
/// 建议用 Stack 包在页面最外层，便于获取同页面的控件坐标。
class SpotlightGuide extends StatefulWidget {
  /// 创建引导。
  const SpotlightGuide({
    required this.steps,
    required this.onComplete,
    super.key,
    this.initialStep = 0,
    this.onStepChanged,
    this.onSkip,
  });

  /// 全部步骤。
  final List<GuideStep> steps;

  /// 完成回调。
  final VoidCallback onComplete;

  /// 起始步骤（用于断点续播）。
  final int initialStep;

  /// 步骤变化回调（用于持久化进度）。
  final void Function(int step)? onStepChanged;

  /// 跳过回调。
  final VoidCallback? onSkip;

  @override
  State<SpotlightGuide> createState() => SpotlightGuideState();
}

/// 引导状态。
class SpotlightGuideState extends State<SpotlightGuide>
    with SingleTickerProviderStateMixin {
  late int _index = widget.initialStep;

  late final AnimationController _pulseController;

  /// 目标控件的屏幕矩形。
  Rect? _targetRect;

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);

    // 首帧布局完成后才能拿到控件坐标
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  @override
  void didUpdateWidget(SpotlightGuide oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialStep != widget.initialStep) {
      _index = widget.initialStep;
      _measure();
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  /// 计算当前步骤目标控件的位置。
  void _measure() {
    if (!mounted) return;
    if (_index < 0 || _index >= widget.steps.length) return;

    final key = widget.steps[_index].targetKey;
    final ctx = key.currentContext;
    if (ctx == null) {
      // 控件还没挂载（比如在另一个页面），跳过这一步
      debugPrint('引导步骤 $_index 的目标控件未挂载，跳过');
      _next();
      return;
    }

    final box = ctx.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;

    final origin = box.localToGlobal(Offset.zero);
    setState(() {
      _targetRect = origin & box.size;
    });
  }

  /// 前进到下一步。
  void _next() {
    if (_index >= widget.steps.length - 1) {
      widget.onComplete();
      return;
    }
    setState(() => _index++);
    widget.onStepChanged?.call(_index);
    // 等新目标控件布局完成
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  /// 返回上一步。
  void _prev() {
    if (_index <= 0) return;
    setState(() => _index--);
    widget.onStepChanged?.call(_index);
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  /// 跳过。
  void _skip() {
    if (widget.onSkip != null) {
      widget.onSkip!();
    } else {
      widget.onComplete();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final step = widget.steps[_index];
    final rect = _targetRect;

    return Material(
      color: palette.transparentOrBlack,
      child: Stack(
        children: [
          // ── 遮罩 + 聚光灯孔洞 ──────────────────────────────
          Positioned.fill(
            child: GestureDetector(
              // 拦截所有点击，避免用户误触到下层
              onTap: () {},
              behavior: HitTestBehavior.opaque,
              child: CustomPaint(
                painter: _SpotlightPainter(
                  hole: rect,
                  overlayColor: palette.background,
                  isDark: palette.isDark,
                  pulse: _pulseController,
                ),
              ),
            ),
          ),

          // ── 说明气泡 ──────────────────────────────────────
          if (rect != null)
            _GuidedBubble(
              step: step,
              targetRect: rect,
              index: _index,
              total: widget.steps.length,
              onNext: _next,
              onPrev: _prev,
              onSkip: _skip,
            ),
        ],
      ),
    );
  }
}

extension on AppPalette {
  /// 遮罩底色。深色模式下用更黑的底，浅色模式下用更白的底。
  Color get transparentOrBlack => const Color(0x00000000);
}

/// 聚光灯遮罩。
class _SpotlightPainter extends CustomPainter {
  _SpotlightPainter({
    required this.hole,
    required this.overlayColor,
    required this.isDark,
    required this.pulse,
  }) : super(repaint: pulse);

  final Rect? hole;
  final Color overlayColor;
  final bool isDark;
  final Animation<double> pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final full = Path()..addRect(Offset.zero & size);

    // 遮罩颜色：深色模式用更黑的底，浅色用更白的底
    // 黑色 62% 是行业常用值——纯黑压迫感太强
    final scrim = Paint()
      ..color = isDark
          ? Colors.black.withValues(alpha: 0.72)
          : const Color(0xFF0F1A2E).withValues(alpha: 0.62)
      ..style = PaintingStyle.fill;

    if (hole == null) {
      canvas.drawPath(full, scrim);
      return;
    }

    // 孔洞比目标控件略大 6dp，给控件留出呼吸
    final expanded = hole!.inflate(6);
    final rrect = RRect.fromRectAndRadius(
      expanded,
      const Radius.circular(12),
    );

    // 挖洞：全屏矩形减去圆角矩形
    final cutout = Path()..addRRect(rrect);
    final result = Path.combine(PathOperation.difference, full, cutout);

    canvas.drawPath(result, scrim);

    // 孔洞描边：轻微的白/黑边，让边界更清晰
    final borderPaint = Paint()
      ..color = isDark
          ? Colors.white.withValues(alpha: 0.18)
          : Colors.white.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawRRect(rrect, borderPaint);
  }

  @override
  bool shouldRepaint(_SpotlightPainter old) =>
      old.hole != hole || old.isDark != isDark;
}

/// 说明气泡。
class _GuidedBubble extends StatelessWidget {
  const _GuidedBubble({
    required this.step,
    required this.targetRect,
    required this.index,
    required this.total,
    required this.onNext,
    required this.onPrev,
    required this.onSkip,
  });

  final GuideStep step;
  final Rect targetRect;
  final int index;
  final int total;
  final VoidCallback onNext;
  final VoidCallback onPrev;
  final VoidCallback onSkip;

  static const double _bubbleWidth = 300;
  static const double _margin = 16;
  static const double _gap = 14;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final screen = MediaQuery.of(context).size;

    // 估算气泡高度（用于判断放上面还是下面够不够）
    const estimatedHeight = 168.0;

    // 判断位置：优先放控件下方，下方不够则放上方
    final spaceBelow = screen.height - targetRect.bottom;
    final spaceAbove = targetRect.top;

    var placeBelow = spaceBelow >= estimatedHeight + _gap + _margin;
    if (!placeBelow && spaceAbove < estimatedHeight + _gap + _margin) {
      final palette = AppPalette.of(context);
      // 上下都不够（控件很高或屏幕很矮），选空间大的一侧
      placeBelow = spaceBelow > spaceAbove;
    }

    final top = placeBelow
        ? targetRect.bottom + _gap
        : targetRect.top - estimatedHeight - _gap;

    // 水平：居中于控件，但不出屏
    var left = targetRect.center.dx - _bubbleWidth / 2;
    left = left.clamp(_margin, screen.width - _bubbleWidth - _margin);

    return AnimatedPositioned(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      top: top.clamp(_margin, screen.height - estimatedHeight - _margin),
      left: left,
      width: _bubbleWidth,
      child: Material(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        elevation: 0,
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: palette.hairline),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.10),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // 步骤标签
              Row(
                children: [
                  Text(
                    '第 ${index + 1} 步 / 共 $total 步',
                    style: AppTextStyles.label.copyWith(
                      color: palette.textTertiary,
                    ),
                  ),
                  const Spacer(),
                  InkWell(
                    onTap: onSkip,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 2,
                      ),
                      child: Text(
                        '跳过',
                        style: AppTextStyles.label.copyWith(
                          color: palette.textTertiary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                step.title,
                style: AppTextStyles.h3.copyWith(color: palette.ink),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                step.body,
                style: AppTextStyles.caption.copyWith(
                  color: palette.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (index > 0)
                    TextButton(
                      onPressed: onPrev,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        '上一步',
                        style: AppTextStyles.caption.copyWith(
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                  const SizedBox(width: AppSpacing.sm),
                  TextButton(
                    onPressed: onNext,
                    style: TextButton.styleFrom(
                      backgroundColor: palette.ink,
                      foregroundColor: palette.onInk,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                        vertical: AppSpacing.sm,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                    ),
                    child: Text(
                      index == total - 1 ? '知道了' : '下一步',
                      style: AppTextStyles.caption.copyWith(
                        color: palette.onInk,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
