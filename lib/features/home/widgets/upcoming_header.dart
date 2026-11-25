/// 首页分组的标题样式。
///
/// ═══════════════════════════════════════════════════════════════
///  设计取舍
/// ═══════════════════════════════════════════════════════════════
///
/// 用户反馈（v0.42）：「分组标太显眼，丧失了美观性」。
///
/// 上一版用竖条 + 色标 + 贯穿横线，一条线上三次彩色元素，
/// 又把列表切断成几段，视觉噪音过重。
///
/// 现在回归最克制的做法——只用「小号灰字 + 左侧对齐」，
/// 靠**字号和间距**建立层级，不靠装饰。
/// 这是 iOS 设置、Harmony OS 日程列表的通用手法。
///
/// 这里不新建组件（项目已有 SectionHeader 于 app_widgets），
/// 只集中定义标题的文本样式，保证三段标题完全一致。
library;

import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

/// 首页分组标题的统一样式。
abstract final class HomeSectionStyle {
  /// 普通分组标题（最近生日 / 全部生日）。
  ///
  /// 小号、灰色、字重 500——有层级感但不抢眼。
  static TextStyle get normal => AppTextStyles.label.copyWith(
        color: AppColors.textTertiary,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.2,
      );

  /// 强调分组标题（最近生日）。
  ///
  /// 只改文字颜色，不加背景、不加竖条。
  /// 一处淡蓝字已足够引导视线。
  static TextStyle get accent => AppTextStyles.label.copyWith(
        color: AppColors.primary,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
      );
}
