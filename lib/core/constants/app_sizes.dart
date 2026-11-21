/// 应用设计令牌：尺寸、间距、圆角。
///
/// 间距基于 **8dp 栅格**。代码中不得出现裸数值的 padding/margin，
/// 必须引用本文件的令牌。
///
/// 设计依据见 `docs/07-UI设计规范.md`。
library;

/// 间距令牌（8dp 基准）。
abstract final class AppSpacing {
  /// 2dp — 极紧凑，用于标签内部。
  static const double xxs = 2;

  /// 4dp — 紧凑。
  static const double xs = 4;

  /// 8dp — 元素间距。
  static const double sm = 8;

  /// 12dp — 组内间距。
  static const double md = 12;

  /// 16dp — **标准页面边距**。
  static const double lg = 16;

  /// 24dp — 区块间距。
  static const double xl = 24;

  /// 32dp — 大区块分隔。
  static const double xxl = 32;

  /// 48dp — 页面级留白。
  static const double huge = 48;
}

/// 圆角令牌。
abstract final class AppRadius {
  /// 8dp — 标签、小按钮。
  static const double sm = 8;

  /// 12dp — 输入框、次级卡片。
  static const double md = 12;

  /// 16dp — 主卡片。
  static const double lg = 16;

  /// 24dp — 弹窗、底部面板。
  static const double xl = 24;

  /// 999dp — 头像、圆形按钮（完全圆角）。
  static const double full = 999;
}

/// 固定尺寸令牌。
abstract final class AppSizes {
  /// 底部导航栏高度（不含安全区）。
  static const double bottomNavHeight = 64;

  /// 顶部标题栏高度。
  static const double appBarHeight = 56;

  /// 列表项高度。
  static const double listTileHeight = 72;

  /// 头像尺寸：列表项内。
  static const double avatarSm = 48;

  /// 头像尺寸：详情页。
  static const double avatarLg = 96;

  /// 按钮高度。
  static const double buttonHeight = 48;

  /// 输入框高度。
  static const double inputHeight = 48;

  /// 最小可点击区域（无障碍要求）。
  static const double minTapTarget = 48;

  /// 空态插画尺寸。
  static const double emptyIllustration = 96;
}
