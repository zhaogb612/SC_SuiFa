/// 可删除的生日列表。
///
/// ═══════════════════════════════════════════════════════════════
///  为什么单独抽一个组件
/// ═══════════════════════════════════════════════════════════════
///
/// 用户反馈 1：「删除当前生日角色后，上面的卡片还在」。
///
/// 根因：Dismissible 有个硬性要求——
/// `onDismissed` 触发后，这一项必须**立刻从 widget 树里消失**，
/// 否则 Flutter 会抛 "A dismissed Dismissible widget is still part
/// of the tree" 红屏。
///
/// 旧实现直接 `onDismissed: (_) => onRemovePerson(id)`，
/// 数据删除是异步的，等数据库返回时 Dismissible 早就被标记为已移除，
/// 但列表还没重建，于是红屏；同时今日卡片来自另一个 Provider
/// （todayPersonsProvider），没被触发刷新，所以卡片残留。
///
/// 正确做法：
///   1. 确认删除 → Dismissible 播放消失动画
///   2. onDismissed 里**立即**把该项从本地可见列表移除（setState）
///   3. 同时异步删数据库
///   4. 数据流更新后，父级重建，两者对齐
///
/// 这个组件用一个本地 `_removed` 集合实现第 2 步，
/// 不等数据库就能立刻反映到界面。
library;

import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/app_icon.dart';
import 'birthday_tile.dart';
import '../home_providers.dart';

/// 可删除的生日列表。
///
/// 内部维护「已被滑走的 id」，让 Dismissible 能立刻从树中消失，
/// 同时把删除请求交给外部处理。
class RemovableBirthdayList extends StatefulWidget {
  /// 创建列表。
  const RemovableBirthdayList({
    required this.items,
    super.key,
    this.onOpen,
    this.onRemove,
  });

  /// 要展示的条目。
  final List<PersonWithCountdown> items;

  /// 点击进入详情。
  final void Function(int personId)? onOpen;

  /// 确认删除后调用。
  final Future<void> Function(int personId)? onRemove;

  @override
  State<RemovableBirthdayList> createState() => _RemovableBirthdayListState();
}

class _RemovableBirthdayListState extends State<RemovableBirthdayList> {
  /// 已滑走的 id。父级数据更新前，先靠它把项藏起来。
  final Set<int> _removed = {};

  @override
  void didUpdateWidget(RemovableBirthdayList old) {
    super.didUpdateWidget(old);
    // 数据源更新后，清掉已经不在列表里的 id，避免集合无限增长
    if (widget.items.length != old.items.length) {
      final alive = widget.items.map((e) => e.person.id).toSet();
      _removed.removeWhere((id) => !alive.contains(id));
    }
  }

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);

    // 过滤掉已滑走的
    final visible = widget.items
        .where((e) => !_removed.contains(e.person.id))
        .toList();

    if (visible.isEmpty) return const SizedBox.shrink();

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: visible.length,
      itemBuilder: (context, index) {
        final item = visible[index];
        final id = item.person.id;

        return Dismissible(
          key: ValueKey('birthday-$id'),
          direction: DismissDirection.endToStart,
          background: const _DismissBackground(),
          confirmDismiss: (_) => _confirm(context, item),
          onDismissed: (_) async {
            // 关键：先本地移除，让 Dismissible 立刻从树中消失，
            // 避免 "still part of the tree" 红屏
            setState(() => _removed.add(id));
            // 再异步删数据库
            await widget.onRemove?.call(id);
          },
          child: BirthdayTile(
            item: item,
            showDivider: index < visible.length - 1,
            onTap: () => widget.onOpen?.call(id),
          ),
        );
      },
    );
  }

  /// 删除前确认。生日记录是用户手动积累的，误删会很恼火。
  Future<bool> _confirm(
    BuildContext context,
    PersonWithCountdown item,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除这条生日记录？'),
        content: Text(
          '「${item.person.displayName}」的生日和提醒规则都会被删除，'
          '此操作无法撤销。',
        ),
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
    return ok ?? false;
  }
}

/// 滑动时露出的红色删除背景。
class _DismissBackground extends StatelessWidget {
  const _DismissBackground();

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: AppSpacing.lg),
      color: AppColors.danger.withValues(alpha: 0.12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(
            AppIcons.trash,
            size: 16,
            color: AppColors.danger,
            semanticLabel: '删除',
          ),
          const SizedBox(width: AppSpacing.xs),
          Text(
            '删除',
            style: AppTextStyles.label.copyWith(
              color: AppColors.danger,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
