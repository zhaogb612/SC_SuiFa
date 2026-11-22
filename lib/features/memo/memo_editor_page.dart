/// 备忘录编辑页。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/theme/app_text_styles.dart';
import '../../domain/models/memo.dart';
import '../../shared/widgets/app_icon.dart';
import '../../shared/widgets/app_widgets.dart';
import 'memo_providers.dart';

/// 备忘录编辑页。
class MemoEditorPage extends ConsumerStatefulWidget {
  /// 创建页面。
  const MemoEditorPage({super.key, this.memo});

  /// 要编辑的备忘录。为 null 表示新建。
  final Memo? memo;

  @override
  ConsumerState<MemoEditorPage> createState() => _MemoEditorPageState();
}

class _MemoEditorPageState extends ConsumerState<MemoEditorPage> {
  late final TextEditingController _titleController;
  late final TextEditingController _contentController;

  bool _isDone = false;
  bool _isPinned = false;
  DateTime? _remindAt;
  bool _saving = false;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.memo?.title ?? '');
    _contentController =
        TextEditingController(text: widget.memo?.content ?? '');
    _isDone = widget.memo?.isDone ?? false;
    _isPinned = widget.memo?.isPinned ?? false;
    _remindAt = widget.memo?.remindAt;

    _titleController.addListener(_markDirty);
    _contentController.addListener(_markDirty);
  }

  void _markDirty() {
    if (!_dirty) setState(() => _dirty = true);
  }

  @override
  void dispose() {
    _titleController.removeListener(_markDirty);
    _contentController.removeListener(_markDirty);
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  bool get _isEditing => widget.memo != null;

  @override
  Widget build(BuildContext context) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: AppIconButton(
          assetPath: AppIcons.arrowLeft,
          semanticLabel: '返回',
          onPressed: _onBack,
        ),
        title: Text(
          _isEditing ? '编辑' : '新建备忘录',
          style: AppTextStyles.bodyStrong,
        ),
        actions: [
          if (_isEditing)
            AppIconButton(
              assetPath: AppIcons.trash,
              semanticLabel: '删除',
              color: AppColors.danger,
              onPressed: _confirmDelete,
            ),
          if (_saving)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Center(
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else
            AppIconButton(
              assetPath: AppIcons.shield,
              semanticLabel: '保存',
              color: AppColors.primary,
              onPressed: _save,
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 完成/置顶
            Row(
              children: [
                _ToggleChip(
                  label: _isDone ? '已完成' : '标记完成',
                  active: _isDone,
                  icon: AppIcons.shield,
                  onTap: () => setState(() => _isDone = !_isDone),
                ),
                const SizedBox(width: AppSpacing.xs),
                _ToggleChip(
                  label: _isPinned ? '已置顶' : '置顶',
                  active: _isPinned,
                  icon: AppIcons.heart,
                  onTap: () => setState(() => _isPinned = !_isPinned),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),

            // 标题
            TextField(
              controller: _titleController,
              style: AppTextStyles.h2,
              decoration: InputDecoration(
                hintText: '标题（可留空）',
                hintStyle: AppTextStyles.h2.copyWith(
                  color: AppColors.textDisabled,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                filled: false,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),

            // 正文
            TextField(
              controller: _contentController,
              style: AppTextStyles.body,
              maxLines: null,
              minLines: 8,
              autofocus: !_isEditing,
              decoration: InputDecoration(
                hintText: '写点什么…',
                hintStyle: AppTextStyles.body.copyWith(
                  color: AppColors.textDisabled,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                filled: false,
              ),
            ),

            const SizedBox(height: AppSpacing.xl),
            _buildReminderSection(),
          ],
        ),
      ),
    );
  }

  /// 提醒设置。
  Widget _buildReminderSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              '提醒',
              style: AppTextStyles.overline.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
            if (_remindAt != null) ...[
              const SizedBox(width: AppSpacing.xs),
              GestureDetector(
                onTap: () => setState(() => _remindAt = null),
                child: Text(
                  '清除',
                  style: AppTextStyles.label.copyWith(
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        if (_remindAt == null)
          OutlinedButton.icon(
            onPressed: _pickDateTime,
            icon: const AppIcon(AppIcons.bell, size: 16),
            label: const Text('设置提醒时间'),
          )
        else
          InkWell(
            onTap: _pickDateTime,
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Row(
                children: [
                  AppIcon(
                    AppIcons.bell,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      DateFormat('yyyy 年 M 月 d 日 HH:mm')
                          .format(_remindAt!),
                      style: AppTextStyles.body,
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
        const SizedBox(height: AppSpacing.xs),
        Text(
          '提醒会以系统通知发送。若收不到，'
          '请到「设置 → 权限与提醒」检查通知权限。',
          style: AppTextStyles.label.copyWith(
            color: AppColors.textTertiary,
          ),
        ),
      ],
    );
  }

  // ── 操作 ────────────────────────────────────────────────────

  /// 选择提醒时间。
  ///
  /// 用底部弹窗而非全屏 showDatePicker——
  /// 后者的日历视图在手机上占满整屏，用户反馈「太大了」。
  ///
  /// 新方案：
  /// · 顶部快捷选项（1 小时后 / 今晚 8 点 / 明早 9 点）
  /// · 中间紧凑的月历（行高更小）
  /// · 需要精确时间时再点「自定义时间」打开时间选择器
  Future<void> _pickDateTime() async {
    final picked = await showModalBottomSheet<DateTime>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _ReminderPickerSheet(initial: _remindAt),
    );

    if (picked == null || !mounted) return;

    setState(() {
      _remindAt = picked;
      _dirty = true;
    });
  }

  Future<void> _onBack() async {
    if (_dirty && !_saving) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('放弃这条备忘录？'),
          content: const Text('你写的内容还没有保存。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('继续编辑'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.danger,
              ),
              child: const Text('放弃'),
            ),
          ],
        ),
      );
      if (discard != true) return;
    }

    if (mounted) Navigator.of(context).maybePop();
  }

  Future<void> _save() async {
    final content = _contentController.text.trim();
    final title = _titleController.text.trim();

    if (content.isEmpty && title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('内容不能为空')),
      );
      return;
    }

    setState(() => _saving = true);

    try {
      final repo = ref.read(memoRepositoryProvider);
      final now = DateTime.now();

      if (_isEditing) {
        await repo.update(
          widget.memo!.copyWith(
            title: title.isEmpty ? null : title,
            content: content,
            isDone: _isDone,
            isPinned: _isPinned,
            remindAt: _remindAt,
            clearRemindAt: _remindAt == null,
            updatedAt: now,
          ),
        );
      } else {
        await repo.create(
          Memo(
            id: 0,
            title: title.isEmpty ? null : title,
            content: content,
            isDone: _isDone,
            isPinned: _isPinned,
            remindAt: _remindAt,
            createdAt: now,
            updatedAt: now,
          ),
        );
      }

      if (!mounted) return;
      Navigator.of(context).pop();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('已保存')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('保存失败：$e')),
      );
    }
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除这条备忘录？'),
        content: const Text('删除后无法恢复。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('删除'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await ref.read(memoRepositoryProvider).delete(widget.memo!.id);
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('删除失败：$e')),
      );
    }
  }
}

/// 可切换的状态标签。
class _ToggleChip extends StatelessWidget {
  const _ToggleChip({
    required this.label,
    required this.active,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final bool active;
  final String icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
    return Material(
      color: active ? AppColors.primarySoft : AppColors.surfaceSunken,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: 6,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(
                icon,
                size: 12,
                color: active ? AppColors.primary : AppColors.textSecondary,
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: AppTextStyles.label.copyWith(
                  color:
                      active ? AppColors.primary : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
/// 提醒时间选择弹窗。
///
/// ═══════════════════════════════════════════════════════════════
///  为什么不用 showDatePicker
/// ═══════════════════════════════════════════════════════════════
///
/// Material 的 showDatePicker 在手机上会**占满整屏**，
/// 日历格子很大，用户反馈「太大了」。
///
/// 这里改用底部弹窗 + 紧凑月历：
/// · 快捷选项放在最上面，多数场景一键搞定
/// · 月历行高压缩到 36dp（系统默认约 48dp）
/// · 选完日期直接出时间选择器
class _ReminderPickerSheet extends StatefulWidget {
  const _ReminderPickerSheet({this.initial});

  final DateTime? initial;

  @override
  State<_ReminderPickerSheet> createState() => _ReminderPickerSheetState();
}

class _ReminderPickerSheetState extends State<_ReminderPickerSheet> {
  late DateTime _month;
  DateTime? _date;

  @override
  void initState() {
    super.initState();
    final base = widget.initial ?? DateTime.now();
    _month = DateTime(base.year, base.month);
    _date = base;
  }

  @override
  Widget build(BuildContext context) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.xl),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 拖动条
            Container(
              margin: const EdgeInsets.only(top: AppSpacing.sm),
              width: 32,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.hairline,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            // 标题
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Text('设定提醒时间', style: AppTextStyles.h3),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('取消'),
                  ),
                ],
              ),
            ),

            // 快捷选项
            _buildQuickOptions(),

            const SizedBox(height: AppSpacing.sm),
            Divider(color: AppColors.hairline, height: 1),
            const SizedBox(height: AppSpacing.sm),

            // 紧凑月历
            _buildMonthHeader(),
            _buildWeekdayRow(),
            _buildCompactGrid(),

            // 确认按钮
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _date == null ? null : _confirmDate,
                  child: Text(
                    _date == null
                        ? '请选择日期'
                        : '选择 ${_date!.month} 月 ${_date!.day} 日',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 快捷选项。
  Widget _buildQuickOptions() {
    final now = DateTime.now();
    final tonight = DateTime(now.year, now.month, now.day, 20);
    final tomorrowMorning =
        DateTime(now.year, now.month, now.day + 1, 9);

    final options = <(String, DateTime)>[
      ('1 小时后', now.add(const Duration(hours: 1))),
      if (tonight.isAfter(now)) ('今晚 20:00', tonight),
      ('明早 09:00', tomorrowMorning),
      ('明天此时', now.add(const Duration(days: 1))),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Wrap(
        spacing: AppSpacing.xs,
        runSpacing: AppSpacing.xs,
        children: [
          for (final (label, time) in options)
            Material(
              color: AppColors.surfaceSunken,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: InkWell(
                onTap: () => Navigator.of(context).pop(time),
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 7,
                  ),
                  child: Text(
                    label,
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMonthHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Row(
        children: [
          Text(
            '${_month.year} 年 ${_month.month} 月',
            style: AppTextStyles.bodyStrong,
          ),
          const Spacer(),
          IconButton(
            icon: const AppIcon(AppIcons.arrowLeft, size: 16),
            onPressed: () => setState(() {
              _month = DateTime(_month.year, _month.month - 1);
            }),
            visualDensity: VisualDensity.compact,
          ),
          IconButton(
            icon: const AppIcon(AppIcons.chevronRight, size: 16),
            onPressed: () => setState(() {
              _month = DateTime(_month.year, _month.month + 1);
            }),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }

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
                    fontSize: 10,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// 紧凑月历。
  ///
  /// 每格 36dp 高——比 Material 默认的 48dp 小，
  /// 一屏能放下整月加其他控件。
  Widget _buildCompactGrid() {
    final days = DateTime(_month.year, _month.month + 1, 0).day;
    final firstWeekday = DateTime(_month.year, _month.month, 1).weekday;
    final leading = firstWeekday - 1;

    final now = DateTime.now();

    final cells = <Widget>[];
    for (var i = 0; i < leading; i++) {
      cells.add(const SizedBox.shrink());
    }

    for (var d = 1; d <= days; d++) {
      final date = DateTime(_month.year, _month.month, d);
      final isToday = date.year == now.year &&
          date.month == now.month &&
          date.day == now.day;
      final isSelected = _date != null &&
          _date!.year == date.year &&
          _date!.month == date.month &&
          _date!.day == date.day;

      cells.add(
        GestureDetector(
          onTap: () => setState(() => _date = date),
          child: Container(
            height: 36,
            margin: const EdgeInsets.all(1),
            decoration: BoxDecoration(
              color: isSelected
                  ? AppColors.primary
                  : (isToday ? AppColors.primarySoft : Colors.transparent),
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Center(
              child: Text(
                '$d',
                style: AppTextStyles.numberSmall.copyWith(
                  color: isSelected
                      ? AppColors.white
                      : (isToday
                          ? AppColors.primary
                          : AppColors.textPrimary),
                  fontWeight: isSelected || isToday
                      ? FontWeight.w700
                      : FontWeight.w400,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: GridView.count(
        crossAxisCount: 7,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        childAspectRatio: 1.1,
        children: cells,
      ),
    );
  }

  /// 选定日期后，再选时间。
  Future<void> _confirmDate() async {
    final base = _date!;
    final initial = widget.initial ??
        DateTime(base.year, base.month, base.day, 9);

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
      helpText: '选择提醒时间',
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );

    if (time == null || !mounted) return;

    Navigator.of(context).pop(
      DateTime(base.year, base.month, base.day, time.hour, time.minute),
    );
  }
}
