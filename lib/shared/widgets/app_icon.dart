/// 应用图标组件（全 SVG 方案）。
///
/// **这是项目中唯一允许渲染图标的入口。**
/// 禁止使用 `Icon(Icons.xxx)`（Material 字体图标）与 emoji。
///
/// 规则由 `scripts/check-no-material-icons.ps1` 在 CI 中强制执行。
///
/// 设计依据见 `docs/07-UI设计规范.md` §5。
library;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';

/// 图标资源路径常量。
///
/// 图标源文件位于 `assets/icons/`，命名与 Phosphor Icons 保持一致，
/// 便于后续替换或补充。
abstract final class AppIcons {
  static const String _base = 'assets/icons';

  /// 生日（蛋糕）。
  static const String cake = '$_base/cake.svg';

  /// 日历。
  static const String calendar = '$_base/calendar.svg';

  /// 通知开启。
  static const String bell = '$_base/bell.svg';

  /// 通知关闭。
  static const String bellOff = '$_base/bell-off.svg';

  /// 时钟（精确提醒）。
  static const String clock = '$_base/clock.svg';

  /// 电池（后台可靠提醒）。
  static const String battery = '$_base/battery.svg';

  /// 锁（加密）。
  static const String lock = '$_base/lock.svg';

  /// 解锁。
  static const String unlock = '$_base/unlock.svg';

  /// 指纹（生物识别）。
  static const String fingerprint = '$_base/fingerprint.svg';

  /// 日记本。
  static const String notebook = '$_base/notebook.svg';

  /// 搜索。
  static const String search = '$_base/search.svg';

  /// 添加。
  static const String plus = '$_base/plus.svg';

  /// 设置。
  static const String settings = '$_base/settings.svg';

  /// 右箭头。
  static const String chevronRight = '$_base/chevron-right.svg';

  /// 左箭头（返回）。
  static const String arrowLeft = '$_base/arrow-left.svg';

  /// 人物。
  static const String user = '$_base/user.svg';

  /// 收藏。
  static const String heart = '$_base/heart.svg';

  /// 删除。
  static const String trash = '$_base/trash.svg';

  /// 编辑。
  static const String edit = '$_base/edit.svg';

  /// 导出。
  static const String download = '$_base/download.svg';

  /// 导入。
  static const String upload = '$_base/upload.svg';

  /// 权限（盾牌）。
  static const String shield = '$_base/shield.svg';

  /// 图片（头像）。
  static const String image = '$_base/image.svg';

  /// 相机（拍照设置头像）。
  static const String camera = '$_base/camera.svg';

  /// 统计（柱状图）。
  static const String chart = '$_base/chart.svg';

  /// 关闭（叉号）。
  static const String close = '$_base/close.svg';

  /// 日记：摊开的书。
  ///
  /// 与 [memoList] 区分——之前两者都用 notebook，
  /// 底部导航第 2、3 个图标长得一样，用户根本分不清。
  static const String diaryBook = '$_base/diary-book.svg';

  /// 备忘录：带勾选框的清单。
  static const String memoList = '$_base/memo-list.svg';

  /// 导入文件（带折角的文档 + 下箭头）。
  ///
  /// 比原来单纯的「向上箭头」更能表达「往日记里加一个文件」。
  static const String fileImport = '$_base/file-import.svg';

  /// 分享。
  static const String share = '$_base/share.svg';
}

/// 统一的图标组件。
///
/// 用法：
/// ```dart
/// AppIcon(AppIcons.cake, size: 24, color: AppColors.primary)
/// ```
///
/// [color] 为空时使用主题的主文字色。
/// [semanticLabel] 用于无障碍，图标按钮**必须**提供。
class AppIcon extends StatelessWidget {
  /// 创建一个 SVG 图标。
  const AppIcon(
    this.assetPath, {
    super.key,
    this.size = 24,
    this.color,
    this.semanticLabel,
  });

  /// SVG 资源路径，通常来自 [AppIcons]。
  final String assetPath;

  /// 视觉尺寸，默认 24dp。
  final double size;

  /// 描边/填充颜色，默认取主题主文字色。
  final Color? color;

  /// 无障碍标签。图标按钮必须提供。
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final resolvedColor =
        color ?? Theme.of(context).iconTheme.color ?? AppColors.textPrimary;

    final svg = SvgPicture.asset(
      assetPath,
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(resolvedColor, BlendMode.srcIn),
      // 图标加载失败时不抛异常，改为显示占位方块，
      // 避免因单个资源缺失导致整个页面崩溃。
      placeholderBuilder: (_) => _fallback(resolvedColor),
    );

    if (semanticLabel == null) return svg;

    return Semantics(
      label: semanticLabel,
      child: svg,
    );
  }

  /// 资源缺失时的占位。
  Widget _fallback(Color color) {
    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: color.withValues(alpha: 0.35)),
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
      ),
    );
  }
}

/// 圆形图标按钮。
///
/// 最小点击区域满足无障碍要求（48dp）。
class AppIconButton extends StatelessWidget {
  /// 创建一个图标按钮。
  const AppIconButton({
    required this.assetPath,
    required this.semanticLabel,
    super.key,
    this.onPressed,
    this.size = 20,
    this.color,
  });

  /// SVG 资源路径。
  final String assetPath;

  /// 无障碍标签（必填）。
  final String semanticLabel;

  /// 点击回调。为 null 时按钮禁用。
  final VoidCallback? onPressed;

  /// 图标尺寸。
  final double size;

  /// 图标颜色。
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: AppSizes.minTapTarget,
      height: AppSizes.minTapTarget,
      child: IconButton(
        onPressed: onPressed,
        padding: EdgeInsets.zero,
        splashRadius: AppSizes.minTapTarget / 2,
        icon: AppIcon(
          assetPath,
          size: size,
          color: onPressed == null
              ? AppColors.textDisabled
              : (color ?? AppColors.textPrimary),
          semanticLabel: semanticLabel,
        ),
      ),
    );
  }
}
