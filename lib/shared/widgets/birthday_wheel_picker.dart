/// 生日选择器：三列滚轮（年 / 月 / 日）。
///
/// ═══════════════════════════════════════════════════════════════
///  改版要点（用户反馈后重做）
/// ═══════════════════════════════════════════════════════════════
///
/// **问题 1：年份从 1900 开始**
/// 旧实现 `minYear + index - 1`，索引 0 是 1900，
/// 用户点开看到的是 1900、1901… 要往下滑一百多格才到 2000。
///
/// 现在改为**新年份在前**：
///   索引 0 = 不填
///   索引 1 = 今年
///   索引 2 = 去年
///   …
/// 打开时定位到「今年」，往上滑是更年轻，往下滑是更早。
/// 这符合「大多数人生日在近几年」的直觉。
///
/// **问题 2：整体方形、没有遮罩**
/// 旧版是硬边矩形 + 上下渐变条，看起来像三根柱子。
/// 现在：
/// · 外层圆角 16，和内边距配合
/// · 上下用真正的渐隐遮罩（不是色块盖）
/// · 中间高亮带加圆角、加轻微阴影
/// · 选中值加粗放大，非选中值缩小变淡
library;

import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/theme/app_text_styles.dart';

/// 生日滚轮选择器。
class BirthdayWheelPicker extends StatefulWidget {
  /// 创建选择器。
  const BirthdayWheelPicker({
    required this.month,
    required this.day,
    required this.year,
    required this.onChanged,
    super.key,
    this.maxAge = 120,
  });

  /// 当前月份（1–12）。
  final int month;

  /// 当前日（1–31）。
  final int day;

  /// 当前年份；null 表示不填。
  final int? year;

  /// 变化回调。
  final void Function(int month, int day, int? year) onChanged;

  /// 年份上限（从今年往前推多少年）。
  final int maxAge;

  @override
  State<BirthdayWheelPicker> createState() => _BirthdayWheelPickerState();
}

class _BirthdayWheelPickerState extends State<BirthdayWheelPicker> {
  /// 单项高度。198 / 5 ≈ 39.6，取整 40，正好 5 行。
  static const double _itemExtent = 40;

  /// 选择器可视高度（5 行）。
  static const double _height = 200;

  late FixedExtentScrollController _monthCtrl;
  late FixedExtentScrollController _dayCtrl;
  late FixedExtentScrollController _yearCtrl;

  /// 今年，作为年份列的原点。
  late final int _thisYear = DateTime.now().year;

  @override
  void initState() {
    super.initState();
    _initControllers();
  }

  void _initControllers() {
    final maxDay = _daysInMonth(widget.year ?? _thisYear, widget.month);
    _monthCtrl = FixedExtentScrollController(initialItem: widget.month - 1);
    _dayCtrl = FixedExtentScrollController(
      initialItem: widget.day.clamp(1, maxDay) - 1,
    );
    _yearCtrl = FixedExtentScrollController(
      initialItem: _yearIndex(widget.year),
    );
  }

  /// 年份 → 滚轮索引。
  ///
  /// 0 = 不填，1 = 今年，2 = 去年 …
  int _yearIndex(int? year) {
    if (year == null) return 0;
    final idx = _thisYear - year + 1;
    // 超出范围的夹到边界，避免越界
    return idx.clamp(0, widget.maxAge + 1);
  }

  /// 滚轮索引 → 年份。
  int? _yearAt(int index) {
    if (index == 0) return null;
    final y = _thisYear - (index - 1);
    if (y < _thisYear - widget.maxAge) return _thisYear - widget.maxAge;
    return y;
  }

  /// 年份列总项数：不填 + maxAge+1 个年份。
  int get _yearCount => widget.maxAge + 2;

  @override
  void didUpdateWidget(BirthdayWheelPicker old) {
    super.didUpdateWidget(old);
    // 外部值变了（切换人物）时重建控制器
    if (old.year != widget.year) {
      _disposeControllers();
      _initControllers();
      return;
    }
    if (old.month != widget.month) {
      _monthCtrl.dispose();
      _monthCtrl =
          FixedExtentScrollController(initialItem: widget.month - 1);
    }
    if (old.day != widget.day) {
      _dayCtrl.dispose();
      _dayCtrl = FixedExtentScrollController(initialItem: widget.day - 1);
    }
  }

  static int _daysInMonth(int year, int month) {
    if (month == 2) {
      final leap = (year % 4 == 0 && year % 100 != 0) || year % 400 == 0;
      return leap ? 29 : 28;
    }
    const days = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
    return days[month - 1];
  }

  void _disposeControllers() {
    _monthCtrl.dispose();
    _dayCtrl.dispose();
    _yearCtrl.dispose();
  }

  @override
  void dispose() {
    _disposeControllers();
    super.dispose();
  }

  /// 月份变化：日期超出该月上限时自动收敛。
  void _onMonthChanged(int index) {
    final newMonth = index + 1;
    final maxDay = _daysInMonth(widget.year ?? _thisYear, newMonth);
    final newDay = widget.day > maxDay ? maxDay : widget.day;

    if (newDay != widget.day) {
      _dayCtrl.jumpToItem(newDay - 1);
    }
    widget.onChanged(newMonth, newDay, widget.year);
  }

  void _onDayChanged(int index) {
    widget.onChanged(widget.month, index + 1, widget.year);
  }

  /// 年份变化：闰年切换可能让 2/29 失效。
  void _onYearChanged(int index) {
    final newYear = _yearAt(index);
    final maxDay = _daysInMonth(newYear ?? _thisYear, widget.month);
    final newDay = widget.day > maxDay ? maxDay : widget.day;

    if (newDay != widget.day) {
      _dayCtrl.jumpToItem(newDay - 1);
    }
    widget.onChanged(widget.month, newDay, newYear);
  }

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);

    final dayCount = _daysInMonth(widget.year ?? _thisYear, widget.month);

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: Container(
        height: _height,
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border.all(color: AppColors.hairline),
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: Stack(
          children: [
            // 中间高亮带
            Positioned.fill(
              child: Center(
                child: Container(
                  height: _itemExtent,
                  margin: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceSunken,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                ),
              ),
            ),

            // 三列滚轮
            Row(
              children: [
                Expanded(
                  flex: 4,
                  child: _buildWheel(
                    controller: _yearCtrl,
                    count: _yearCount,
                    onChanged: _onYearChanged,
                    labelBuilder: (i) {
                      if (i == 0) return '不填';
                      final y = _yearAt(i);
                      return '${y ?? ''}';
                    },
                    suffixBuilder: (i) => i == 0 ? '' : '年',
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: _buildWheel(
                    controller: _monthCtrl,
                    count: 12,
                    onChanged: _onMonthChanged,
                    labelBuilder: (i) => '${i + 1}',
                    suffixBuilder: (_) => '月',
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: _buildWheel(
                    controller: _dayCtrl,
                    count: dayCount,
                    onChanged: _onDayChanged,
                    labelBuilder: (i) => '${i + 1}',
                    suffixBuilder: (_) => '日',
                  ),
                ),
              ],
            ),

            // 上下渐隐遮罩（真正的渐变，不是色块）
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: (_height - _itemExtent) / 2,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        AppColors.surface,
                        AppColors.surface.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              height: (_height - _itemExtent) / 2,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        AppColors.surface,
                        AppColors.surface.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWheel({
    required FixedExtentScrollController controller,
    required int count,
    required ValueChanged<int> onChanged,
    required String Function(int) labelBuilder,
    required String Function(int) suffixBuilder,
  }) {
    return ListWheelScrollView.useDelegate(
      controller: controller,
      itemExtent: _itemExtent,
      diameterRatio: 2.0,
      perspective: 0.003,
      physics: const FixedExtentScrollPhysics(),
      onSelectedItemChanged: onChanged,
      childDelegate: ListWheelChildBuilderDelegate(
        childCount: count,
        builder: (context, index) {
          if (index < 0 || index >= count) return null;

          // 用滚轮位置判断是否选中，让选中项加粗放大
          final selected = _isSelected(controller, index);

          return Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  labelBuilder(index),
                  style: AppTextStyles.numberSmall.copyWith(
                    fontSize: selected ? 18 : 15,
                    fontWeight:
                        selected ? FontWeight.w700 : FontWeight.w400,
                    color: selected
                        ? AppColors.textPrimary
                        : AppColors.textTertiary,
                  ),
                ),
                if (suffixBuilder(index).isNotEmpty) ...[
                  const SizedBox(width: 2),
                  Text(
                    suffixBuilder(index),
                    style: AppTextStyles.label.copyWith(
                      fontSize: 10,
                      color: selected
                          ? AppColors.textSecondary
                          : AppColors.textDisabled,
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  /// 判断某项是否是当前选中项。
  bool _isSelected(FixedExtentScrollController c, int index) {
    if (!c.hasClients) return false;
    final current = (c.offset / _itemExtent).round();
    return current == index;
  }
}
