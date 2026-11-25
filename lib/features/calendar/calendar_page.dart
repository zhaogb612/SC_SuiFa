/// 日历视图：按月显示生日。
///
/// ═══════════════════════════════════════════════════════════════
///  为什么用自绘日历而不是第三方包
/// ═══════════════════════════════════════════════════════════════
///
/// `table_calendar` 之类的包功能很全，但：
/// · 引入额外依赖与体积
/// · 样式定制受限，要迁就它的主题体系
/// · 我们只需要「月视图 + 每天有几个生日」这一种展示
///
/// 自己画一个 GridView 就够了，代码不到 300 行，
/// 而且能完全控制视觉（与全站设计语言一致）。
///
/// ═══════════════════════════════════════════════════════════════
///  功能
/// ═══════════════════════════════════════════════════════════════
///
/// · 月份切换（‹ › 按钮）
/// · 每格显示日期，有生日的格子加圆点标记
/// · 点击某天 → 下方列出当天要过生日的人
/// · 今天高亮
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/theme/app_text_styles.dart';
import '../../data/services/calendar_info_service.dart';
import '../../domain/models/person.dart';
import 'widgets/birthday_row.dart';
import '../../shared/widgets/app_icon.dart';
import '../../shared/widgets/app_widgets.dart';
import '../home/home_providers.dart';

/// 日历页。
class CalendarPage extends ConsumerStatefulWidget {
  /// 创建页面。
  const CalendarPage({super.key, this.onOpenPerson});

  /// 点击人物时的回调。
  final void Function(int personId)? onOpenPerson;

  @override
  ConsumerState<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends ConsumerState<CalendarPage> {
  /// 当前显示的月份（取该月 1 日）。
  late DateTime _month;

  /// 选中的日期。
  DateTime? _selected;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
    _selected = DateTime(now.year, now.month, now.day);
  }

  @override
  Widget build(BuildContext context) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
    final asyncPersons = ref.watch(personListProvider);
    final persons = asyncPersons.asData?.value ?? const <Person>[];

    // ═══════════════════════════════════════════════════════════
    //  整页可滚动，而不是只让底部列表滚
    // ═══════════════════════════════════════════════════════════
    //
    // 用户反馈：「角色生日区域太小，显示不完全」。
    //
    // 旧布局是 Column + Expanded：
    //   头部/月历/信息卡占固定高度，只剩底部一点空间给生日列表。
    //   当天如果有 5 个人过生日，只能看到 2-3 个，要滚动还得
    //   在很小的区域里操作，很难用。
    //
    // 新布局：整个页面放进 CustomScrollView。
    //   月历、信息卡、生日列表连成一个整体，
    //   用户上下滑动就能看到全部内容，不再有「区域太小」。
    //
    // 另外用 SliverAppBar 让头部随滚动收起，
    // 看完月历往下翻时，日期标题自动缩小让位——
    // 这是 iOS / Harmony OS 原生应用常见的手法。
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            // 收起式头部
            SliverToBoxAdapter(child: _buildHeader()),

            // 星期标题
            SliverToBoxAdapter(child: _buildWeekdayRow()),

            // 月网格
            SliverToBoxAdapter(child: _buildMonthGrid(persons)),

            // 农历/星座/宜忌信息卡
            SliverToBoxAdapter(child: _buildDayInfoCard()),

            // 当天生日列表
            _buildBirthdaySliver(persons),

            // 底部留白，避免最后一项被手势条遮挡
            const SliverToBoxAdapter(
              child: SizedBox(height: AppSpacing.huge),
            ),
          ],
        ),
      ),
    );
  }

  /// 当天生日列表（sliver 版本，随整页一起滚动）。
  Widget _buildBirthdaySliver(List<Person> persons) {
    final selected = _selected;
    if (selected == null) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }

    final birthdayPeople = persons
        .where((p) =>
            p.birthMonth == selected.month && p.birthDay == selected.day)
        .toList();

    return SliverMainAxisGroup(
      slivers: [
        // 分组标题
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.xs,
            ),
            child: Row(
              children: [
                Text(
                  '${selected.month} 月 ${selected.day} 日过生日',
                  style: AppTextStyles.overline.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
                if (birthdayPeople.isNotEmpty) ...[
                  const SizedBox(width: AppSpacing.xs),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Text(
                      '${birthdayPeople.length} 位',
                      style: AppTextStyles.label.copyWith(
                        color: AppColors.primary,
                        fontSize: 10,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),

        // 空状态 或 列表
        if (birthdayPeople.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.xl,
              ),
              child: Center(
                child: Text(
                  '这天没有人生日',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textDisabled,
                  ),
                ),
              ),
            ),
          )
        else
          SliverList.builder(
            itemCount: birthdayPeople.length,
            itemBuilder: (context, index) {
              final p = birthdayPeople[index];
              return BirthdayRow(
                person: p,
                onTap: () => widget.onOpenPerson?.call(p.id),
              );
            },
          ),
      ],
    );
  }

  // ── 头部 ────────────────────────────────────────────────────

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('日历', style: AppTextStyles.h1),
                const SizedBox(height: 2),
                Text(
                  '${_month.year} 年 ${_month.month} 月',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          // 月份切换
          _NavButton(
            icon: AppIcons.arrowLeft,
            label: '上个月',
            onTap: () => _shiftMonth(-1),
          ),
          const SizedBox(width: AppSpacing.xs),
          _NavButton(
            icon: AppIcons.chevronRight,
            label: '下个月',
            onTap: () => _shiftMonth(1),
          ),
          const SizedBox(width: AppSpacing.xs),
          // 回到今天
          TextButton(
            onPressed: _goToday,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
              ),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              '今天',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _shiftMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
    });
  }

  void _goToday() {
    final now = DateTime.now();
    setState(() {
      _month = DateTime(now.year, now.month);
      _selected = DateTime(now.year, now.month, now.day);
    });
  }

  /// 选中日期的农历与宜忌信息卡。
  ///
  /// 展示客观的历法信息（农历、干支、星座、节气、宜忌、冲煞），
  /// 不编造「今日运势好/差」这类没有依据的结论。
  Widget _buildDayInfoCard() {
    final selected = _selected;
    if (selected == null) return const SizedBox.shrink();

    final info = const CalendarInfoService().infoOf(selected);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 第一行：农历日期 + 星座
              Row(
                children: [
                  Expanded(
                    child: Text(
                      info.lunarText,
                      style: AppTextStyles.bodyStrong,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  _tag(info.constellation, AppColors.primary),
                  if (info.jieQi.isNotEmpty) ...[
                    const SizedBox(width: AppSpacing.xs),
                    _tag(info.jieQi, AppColors.danger),
                  ],
                ],
              ),
              const SizedBox(height: AppSpacing.xs),

              // 第二行：干支 + 生肖 + 星期
              Text(
                '年 月 '
                '日 · 年 · ',
                style: AppTextStyles.label.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),

              // 宜忌
              if (info.yi.isNotEmpty || info.ji.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                if (info.yi.isNotEmpty)
                  _buildYiJi('宜', info.yi, AppColors.primary),
                if (info.ji.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  _buildYiJi('忌', info.ji, AppColors.danger),
                ],
              ],

              // 冲煞
              if (info.chong.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  '冲煞：',
                  style: AppTextStyles.label.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _tag(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        text,
        style: AppTextStyles.label.copyWith(color: color, fontSize: 10),
      ),
    );
  }

  Widget _buildYiJi(String label, List<String> items, Color color) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(3),
          ),
          child: Center(
            child: Text(
              label,
              style: AppTextStyles.label.copyWith(
                color: color,
                fontSize: 9,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            items.take(6).join(' · '),
            style: AppTextStyles.label.copyWith(
              color: AppColors.textSecondary,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  // ── 星期标题 ────────────────────────────────────────────────

  Widget _buildWeekdayRow() {
    const labels = ['一', '二', '三', '四', '五', '六', '日'];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Row(
        children: [
          for (final l in labels)
            Expanded(
              child: Center(
                child: Text(
                  l,
                  style: AppTextStyles.label.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ── 月网格 ──────────────────────────────────────────────────

  Widget _buildMonthGrid(List<Person> persons) {
    // 该月有生日的人，按日分组
    final byDay = <int, List<Person>>{};
    for (final p in persons) {
      if (p.birthMonth != _month.month) continue;
      byDay.putIfAbsent(p.birthDay, () => []).add(p);
    }

    final days = _daysInMonth(_month.year, _month.month);

    // 该月 1 日是周几（1=周一，7=周日）
    final firstWeekday = DateTime(_month.year, _month.month, 1).weekday;

    // 前置空格数
    final leading = firstWeekday - 1;

    final cells = <Widget>[];
    for (var i = 0; i < leading; i++) {
      cells.add(const SizedBox.shrink());
    }

    final now = DateTime.now();
    for (var d = 1; d <= days; d++) {
      final date = DateTime(_month.year, _month.month, d);
      final isToday = date.year == now.year &&
          date.month == now.month &&
          date.day == now.day;
      final isSelected = _selected != null &&
          _selected!.year == date.year &&
          _selected!.month == date.month &&
          _selected!.day == date.day;

      cells.add(
        _DayCell(
          day: d,
          isToday: isToday,
          isSelected: isSelected,
          birthdayCount: byDay[d]?.length ?? 0,
          lunarLabel: const CalendarInfoService().shortLabel(date),
          onTap: () => setState(() => _selected = date),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      child: GridView.count(
        crossAxisCount: 7,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        childAspectRatio: 1.0,
        children: cells,
      ),
    );
  }

  static int _daysInMonth(int year, int month) {
    return DateTime(year, month + 1, 0).day;
  }

  // ── 当天列表 ────────────────────────────────────────────────

  Widget _buildSelectedDayList(List<Person> persons) {
    final selected = _selected;
    if (selected == null) {
      return const SizedBox.shrink();
    }

    final birthdayPeople = persons
        .where((p) =>
            p.birthMonth == selected.month && p.birthDay == selected.day)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.xs,
          ),
          child: Row(
            children: [
              Text(
                '${selected.month} 月 ${selected.day} 日',
                style: AppTextStyles.overline.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
              if (birthdayPeople.isNotEmpty) ...[
                const SizedBox(width: AppSpacing.xs),
                Text(
                  '${birthdayPeople.length} 位过生日',
                  style: AppTextStyles.label.copyWith(
                    color: AppColors.primary,
                  ),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: birthdayPeople.isEmpty
              ? Center(
                  child: Text(
                    '这天没有人生日',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.textDisabled,
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.only(
                    bottom: AppSpacing.huge,
                  ),
                  itemCount: birthdayPeople.length,
                  itemBuilder: (context, index) {
                    final p = birthdayPeople[index];
                    return Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => widget.onOpenPerson?.call(p.id),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.lg,
                            vertical: AppSpacing.sm,
                          ),
                          child: Row(
                            children: [
                              AppAvatar(
                                name: p.displayName,
                                size: 36,
                                imagePath: p.avatarPath,
                                imageUrl: p.avatarUrl,
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Text(
                                  p.displayName,
                                  style: AppTextStyles.bodyStrong,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              AppIcon(
                                AppIcons.chevronRight,
                                size: 14,
                                color: AppColors.textTertiary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

/// 月份切换按钮。
class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final String icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
    return Material(
      color: AppColors.surfaceSunken,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: SizedBox(
          width: 32,
          height: 32,
          child: Center(
            child: AppIcon(icon, size: 14, semanticLabel: label),
          ),
        ),
      ),
    );
  }
}

/// 单日格子。
class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.isToday,
    required this.isSelected,
    required this.birthdayCount,
    required this.lunarLabel,
    required this.onTap,
  });

  final int day;
  final bool isToday;
  final bool isSelected;
  final int birthdayCount;

  /// 农历或节气的短标签（如「廿二」「立冬」）。
  final String lunarLabel;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
    // 选中态：品牌色实心
    // 今天：品牌色浅底
    // 有生日：下方小圆点
    final bgColor = isSelected
        ? AppColors.primary
        : (isToday ? AppColors.primarySoft : Colors.transparent);

    final textColor = isSelected
        ? AppColors.white
        : (isToday ? AppColors.primary : AppColors.textPrimary);

    // 农历小字：选中时用白色半透明，否则用弱化色
    final lunarColor = isSelected
        ? AppColors.white.withValues(alpha: 0.75)
        : AppColors.textTertiary;

    return Padding(
      padding: const EdgeInsets.all(1),
      child: Material(
        color: bgColor,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '$day',
                style: AppTextStyles.numberSmall.copyWith(
                  color: textColor,
                  fontSize: 14,
                  height: 1.1,
                  fontWeight:
                      isToday || isSelected ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
              // 农历 / 节气
              if (lunarLabel.isNotEmpty)
                Text(
                  lunarLabel,
                  style: AppTextStyles.label.copyWith(
                    color: lunarColor,
                    fontSize: 8,
                    height: 1.1,
                    letterSpacing: 0,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                ),
              if (birthdayCount > 0) ...[
                const SizedBox(height: 1),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0;
                        i < (birthdayCount > 3 ? 3 : birthdayCount);
                        i++)
                      Container(
                        width: 3,
                        height: 3,
                        margin: const EdgeInsets.symmetric(horizontal: 0.5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isSelected
                              ? AppColors.white
                              : AppColors.primary,
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
