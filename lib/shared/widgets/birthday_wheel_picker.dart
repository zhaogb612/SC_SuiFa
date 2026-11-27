/// 生日选择器：轮盘式三人选择（月 / 日 / 年）。
///
/// ═══════════════════════════════════════════════════════════════
///  为什么重做
/// ═══════════════════════════════════════════════════════════════
///
/// 用户反馈：「添加人物生日的页面，选择生日的列表太长，不符合整体页面」。
///
/// 旧实现两个问题：
///
/// 1. **年份用 DropdownButtonFormField，121 个选项**
///    点开是一个覆盖半屏的长列表，要滑很久才能翻到 1990 年。
///    iOS 的日期选择器、Android 的 DatePicker、
///    微信的生日设置——没有一个是这么做的。
///
/// 2. **月/日也是下拉框**
///    两次点击才能选定，且不能直观看到相邻选项。
///
/// ═══════════════════════════════════════════════════════════════
///  现在的做法
/// ═══════════════════════════════════════════════════════════════
///
/// 三列轮盘（Wheel）横向排列：
///   [ 1995 ] [ 3 ] [ 24 ]
///     年       月    日
///
/// · 滚轮可以连续滑动，手指不用抬起
/// · 上下留出相邻值，能一眼看到「再滑一格会变成什么」
/// · 中间高亮带，明确当前选中值
/// · 高度固定在 180，不撑破页面
/// · 年列可以选「不填」，对应动漫角色常见的情况
///
/// 这是 iOS / Material 日期选择器的共同形态，
/// 大厂 App（微信、支付宝、淘宝）的生日设置页都是这个模式。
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
    this.showYear = true,
    this.minYear = 1900,
  });

  /// 当前月份（1–12）。
  final int month;

  /// 当前日（1–31）。
  final int day;

  /// 当前年份；null 表示不填。
  final int? year;

  /// 变化回调。
  final void Function(int month, int day, int? year) onChanged;

  /// 是否显示年份列。
  final bool showYear;

  /// 年份下限。
  final int minYear;

  @override
  State<BirthdayWheelPicker> createState() => _BirthdayWheelPickerState();
}

class _BirthdayWheelPickerState extends State<BirthdayWheelPicker> {
  /// 单项高度。180 / 5 = 36，正好显示 5 行。
  static const double _itemExtent = 36;

  /// 选择器可视高度。
  static const double _height = 180;

  late FixedExtentScrollController _monthCtrl;
  late FixedExtentScrollController _dayCtrl;
  late FixedExtentScrollController _yearCtrl;

  @override
  void initState() {
    super.initState();
    _initControllers();
  }

  void _initControllers() {
    final maxDay = _daysInMonth(widget.year ?? 2024, widget.month);
    _monthCtrl = FixedExtentScrollController(initialItem: widget.month - 1);
    _dayCtrl =
        FixedExtentScrollController(initialItem: widget.day.clamp(1, maxDay) - 1);
    // 年份列第一项是「不填」，所以索引要 +1
    final yearCount = _yearCount;
    final yearIdx = widget.year == null
        ? 0
        : (widget.year! - widget.minYear + 1).clamp(0, yearCount - 1);
    _yearCtrl = FixedExtentScrollController(initialItem: yearIdx);
  }

  @override
  void didUpdateWidget(BirthdayWheelPicker old) {
    super.didUpdateWidget(old);
    // 外部改了值（比如切换人物）时重建控制器
    if (old.month != widget.month ||
        old.day != widget.day ||
        old.year != widget.year) {
      _disposeControllers();
      _initControllers();
    }
  }

  int get _yearCount =>
      DateTime.now().year - widget.minYear + 2; // +1 不填，+1 闭合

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

  /// 月份变化时，若日期超出该月上限则自动收敛。
  void _onMonthChanged(int index) {
    final newMonth = index + 1;
    final maxDay = _daysInMonth(widget.year ?? 2024, newMonth);
    final newDay = widget.day > maxDay ? maxDay : widget.day;

    // 日期被修正时，同步滚轮位置
    if (newDay != widget.day) {
      _dayCtrl.jumpToItem(newDay - 1);
    }
    widget.onChanged(newMonth, newDay, widget.year);
  }

  void _onDayChanged(int index) {
    widget.onChanged(widget.month, index + 1, widget.year);
  }

  void _onYearChanged(int index) {
    final newYear = index == 0 ? null : widget.minYear + index - 1;
    // 闰年切换可能让 2/29 失效
    final maxDay = _daysInMonth(newYear ?? 2024, widget.month);
    final newDay = widget.day > maxDay ? maxDay : widget.day;
    if (newDay != widget.day) {
      _dayCtrl.jumpToItem(newDay - 1);
    }
    widget.onChanged(widget.month, newDay, newYear);
  }

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);

    final dayCount = _daysInMonth(widget.year ?? 2024, widget.month);

    return Container(
      height: _height,
      decoration: BoxDecoration(
        color: AppColors.surfaceSunken,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Stack(
        children: [
          // 中间选中高亮带
          Positioned.fill(
            child: Center(
              child: Container(
                height: _itemExtent,
                margin: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.15),
                  ),
                ),
              ),
            ),
          ),

          // 三列滚轮
          Row(
            children: [
              if (widget.showYear) ...[
                Expanded(
                  flex: 4,
                  child: _buildWheel(
                    controller: _yearCtrl,
                    count: _yearCount,
                    onChanged: _onYearChanged,
                    labelBuilder: (i) =>
                        i == 0 ? '不填' : '${widget.minYear + i - 1}',
                    suffix: '年',
                  ),
                ),
              ],
              Expanded(
                flex: 3,
                child: _buildWheel(
                  controller: _monthCtrl,
                  count: 12,
                  onChanged: _onMonthChanged,
                  labelBuilder: (i) => '${i + 1}',
                  suffix: '月',
                ),
              ),
              Expanded(
                flex: 3,
                child: _buildWheel(
                  controller: _dayCtrl,
                  count: dayCount,
                  onChanged: _onDayChanged,
                  labelBuilder: (i) => '${i + 1}',
                  suffix: '日',
                ),
              ),
            ],
          ),

          // 上下渐隐遮罩，让边缘柔和
          IgnorePointer(
            child: Column(
              children: [
                _buildFade(top: true),
                const Spacer(),
                _buildFade(top: false),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFade({required bool top}) {
    return Container(
      height: (_height - _itemExtent) / 2,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: top ? Alignment.topCenter : Alignment.bottomCenter,
          end: top ? Alignment.bottomCenter : Alignment.topCenter,
          colors: [
            AppColors.surfaceSunken,
            AppColors.surfaceSunken.withValues(alpha: 0),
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
    required String suffix,
  }) {
    return ListWheelScrollView.useDelegate(
      controller: controller,
      itemExtent: _itemExtent,
      // 弧度小一点，看起来更像 iOS 的滚轮
      diameterRatio: 2.2,
      perspective: 0.002,
      physics: const FixedExtentScrollPhysics(),
      onSelectedItemChanged: onChanged,
      childDelegate: ListWheelChildBuilderDelegate(
        childCount: count,
        builder: (context, index) {
          if (index < 0 || index >= count) return null;
          return Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  labelBuilder(index),
                  style: AppTextStyles.numberSmall.copyWith(
                    fontSize: 16,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(width: 2),
                Text(
                  suffix,
                  style: AppTextStyles.label.copyWith(
                    color: AppColors.textTertiary,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
