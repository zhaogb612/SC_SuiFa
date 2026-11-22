/// 提醒规则编辑页。
///
/// ═══════════════════════════════════════════════════════════════
///  解决什么问题
/// ═══════════════════════════════════════════════════════════════
///
/// 之前提醒规则是**创建人物时写死的**（提前 3 天 + 当天，9:00），
/// 用户完全无法修改。想改成提前 1 天、或改到晚上 8 点，都做不到。
///
/// 本页提供：
/// · 调整提前天数
/// · 调整提醒时间（系统时间选择器）
/// · 启用/关闭单条规则
/// · 删除 / 添加规则
///
/// 每次变更后**立即重排通知**——这是「改了立刻生效」的关键。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/providers.dart';
import '../../core/theme/app_text_styles.dart';
import '../../domain/models/person.dart';
import '../../domain/models/reminder_rule.dart';
import '../../shared/widgets/app_icon.dart';
import '../../shared/widgets/app_widgets.dart';

/// 提醒编辑页。
class ReminderEditPage extends ConsumerStatefulWidget {
  /// 创建页面。
  const ReminderEditPage({required this.person, super.key});

  /// 所属人物。
  final Person person;

  @override
  ConsumerState<ReminderEditPage> createState() => _ReminderEditPageState();
}

class _ReminderEditPageState extends ConsumerState<ReminderEditPage> {
  List<ReminderRule>? _rules;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final rules =
        await ref.read(personRepositoryProvider).rulesOf(widget.person.id);
    if (!mounted) return;
    setState(() {
      _rules = rules;
      _loading = false;
    });
  }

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
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('提醒设置'),
        actions: [
          TextButton(onPressed: _addRule, child: const Text('添加')),
        ],
      ),
      body: _loading
          ? const LoadingState()
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.huge,
              ),
              children: [
                Text(
                  '为「${widget.person.displayName}」设置提醒时间',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                if ((_rules ?? []).isEmpty)
                  _buildEmpty()
                else
                  for (final rule in _rules!) ...[
                    _ReminderCard(
                      rule: rule,
                      onToggle: (v) => _toggle(rule, v),
                      onChangeOffset: () => _pickOffset(rule),
                      onChangeTime: () => _pickTime(rule),
                      onDelete: () => _delete(rule),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],

                const SizedBox(height: AppSpacing.xl),
                _buildHint(),
              ],
            ),
    );
  }

  Widget _buildEmpty() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: AppColors.surfaceSunken,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        children: [
          Text('还没有提醒', style: AppTextStyles.bodyStrong),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '点右上角「添加」创建一条提醒',
            style: AppTextStyles.caption.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHint() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceSunken,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppIcon(
                AppIcons.bell,
                size: 14,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text('提醒说明', style: AppTextStyles.bodyStrong),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '「提前天数」表示在生日前多少天提醒，设为 0 表示当天。\n\n'
            '修改后会立即重新排程，不需要重启应用。\n\n'
            '若收不到提醒，请到「设置 → 权限与提醒」发送测试通知检查。',
            style: AppTextStyles.caption.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  // ── 操作 ────────────────────────────────────────────────────

  /// 重新排程通知。
  ///
  /// ⚠️ 每次变更后必须调用。没有它的话数据库更新了，
  /// 但通知仍按旧时间——用户看到「改了没用」。
  Future<void> _reschedule() async {
    final result = await ref.read(reminderServiceProvider).reschedule();
    if (!mounted) return;

    if (!result.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('提醒排程失败：${result.error}')),
      );
    }
  }

  Future<void> _addRule() async {
    final repo = ref.read(personRepositoryProvider);
    await repo.addRule(
      ReminderRule(
        id: 0,
        personId: widget.person.id,
        offsetDays: 0,
        minuteOfDay: 540, // 09:00
        enabled: true,
      ),
    );
    await _reschedule();
    await _load();
  }

  Future<void> _toggle(ReminderRule rule, bool enabled) async {
    final repo = ref.read(personRepositoryProvider);
    await repo.updateRule(rule.copyWith(enabled: enabled));
    await _reschedule();
    await _load();
  }

  Future<void> _delete(ReminderRule rule) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除这条提醒？'),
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

    final repo = ref.read(personRepositoryProvider);
    await repo.deleteRule(rule.id);
    await _reschedule();
    await _load();
  }

  Future<void> _pickOffset(ReminderRule rule) async {
    final picked = await showModalBottomSheet<int>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Text('提前多少天提醒', style: AppTextStyles.h3),
            ),
            for (final d in const [0, 1, 2, 3, 5, 7, 14, 30])
              ListTile(
                title: Text(d == 0 ? '生日当天' : '提前 $d 天'),
                trailing: rule.offsetDays == d
                    ? AppIcon(
                        AppIcons.shield,
                        size: 18,
                        color: AppColors.primary,
                      )
                    : null,
                onTap: () => Navigator.of(context).pop(d),
              ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ),
      ),
    );

    if (picked == null || !mounted) return;

    final repo = ref.read(personRepositoryProvider);
    await repo.updateRule(rule.copyWith(offsetDays: picked));
    await _reschedule();
    await _load();
  }

  /// 选择提醒时间。
  ///
  /// 这是用户反馈缺失的功能：之前固定 09:00 无法修改。
  Future<void> _pickTime(ReminderRule rule) async {
    final hour = rule.minuteOfDay ~/ 60;
    final minute = rule.minuteOfDay % 60;

    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: hour, minute: minute),
      helpText: '选择提醒时间',
      // 24 小时制，避免 AM/PM 混淆
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );

    if (picked == null || !mounted) return;

    final repo = ref.read(personRepositoryProvider);
    await repo.updateRule(
      rule.copyWith(minuteOfDay: picked.hour * 60 + picked.minute),
    );
    await _reschedule();
    await _load();
  }
}

/// 一条提醒的卡片。
class _ReminderCard extends StatelessWidget {
  const _ReminderCard({
    required this.rule,
    required this.onToggle,
    required this.onChangeOffset,
    required this.onChangeTime,
    required this.onDelete,
  });

  final ReminderRule rule;
  final ValueChanged<bool> onToggle;
  final VoidCallback onChangeOffset;
  final VoidCallback onChangeTime;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
    final enabled = rule.enabled;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        children: [
          Row(
            children: [
              AppIcon(
                AppIcons.bell,
                size: 18,
                color: enabled ? AppColors.primary : AppColors.textDisabled,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  rule.label,
                  style: AppTextStyles.bodyStrong.copyWith(
                    color: enabled
                        ? AppColors.textPrimary
                        : AppColors.textDisabled,
                  ),
                ),
              ),
              Switch(value: enabled, onChanged: onToggle),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Divider(color: AppColors.hairline, height: 1),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: _SettingButton(
                  label: '提前天数',
                  value:
                      rule.offsetDays == 0 ? '当天' : '${rule.offsetDays} 天',
                  onTap: onChangeOffset,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: _SettingButton(
                  label: '提醒时间',
                  value: _timeLabel(rule.minuteOfDay),
                  onTap: onChangeTime,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              InkWell(
                onTap: onDelete,
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.sm),
                  child: AppIcon(
                    AppIcons.trash,
                    size: 16,
                    color: AppColors.textTertiary,
                    semanticLabel: '删除这条提醒',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _timeLabel(int minuteOfDay) {
    final h = (minuteOfDay ~/ 60).toString().padLeft(2, '0');
    final m = (minuteOfDay % 60).toString().padLeft(2, '0');
    return '$h:$m';
  }
}

/// 可点击的设置项。
class _SettingButton extends StatelessWidget {
  const _SettingButton({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: AppColors.surfaceSunken,
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: AppTextStyles.label.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
            const SizedBox(height: 1),
            Row(
              children: [
                Text(
                  value,
                  style: AppTextStyles.numberSmall.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                AppIcon(
                  AppIcons.chevronRight,
                  size: 12,
                  color: AppColors.textTertiary,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
