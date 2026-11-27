/// 人物详情页。
///
/// 展示头像、倒计时、生日、星座与提醒规则。
/// 这是用户最常停留的页面，也是「距生日还有多少天」的核心展示处。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/providers.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/birthday_calculator.dart';
import '../../domain/models/birthday_countdown.dart';
import '../../domain/models/person.dart';
import '../../domain/models/reminder_rule.dart';
import '../../shared/widgets/app_icon.dart';
import '../../shared/widgets/app_toast.dart';
import '../../shared/widgets/app_widgets.dart';
import 'home_providers.dart';
import 'person_edit_page.dart';
import 'reminder_edit_page.dart';

/// 人物详情页。
class PersonDetailPage extends ConsumerWidget {
  /// 创建页面。
  const PersonDetailPage({required this.personId, super.key});

  /// 人物 ID。
  final int personId;

  /// 删除这个人（含提醒规则）。
  ///
  /// 二次确认：生日记录是用户手动积累的，误删很恼火。
  ///
  /// 为什么放在详情页而不是只藏在编辑页：
  /// 用户从首页卡片点进来，最直接的诉求可能是「删掉这个人」，
  /// 让他再进一层编辑页去找删除按钮是多余的。
  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final person = ref.read(personDetailProvider(personId)).asData?.value;
    final name = person?.displayName ?? '这个人';

    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('删除「$name」？'),
        content: const Text('生日记录和提醒规则都会被删除，此操作无法撤销。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.danger,
            ),
            child: const Text('删除'),
          ),
        ],
      ),
    );

    if (ok != true || !context.mounted) return;

    try {
      await ref.read(personRepositoryProvider).delete(personId);
      if (!context.mounted) return;
      // 返回上一页——详情页对应的数据已经不存在了
      Navigator.of(context).pop();
    } catch (e) {
      if (!context.mounted) return;
      AppToast.error(context, '删除失败：$e');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncPerson = ref.watch(personDetailProvider(personId));

    return Scaffold(
      appBar: AppBar(
        leading: AppIconButton(
          assetPath: AppIcons.arrowLeft,
          semanticLabel: '返回',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        actions: [
          AppIconButton(
            assetPath: AppIcons.edit,
            semanticLabel: '编辑',
            onPressed: () async {
              final changed = await Navigator.of(context).push<bool>(
                MaterialPageRoute(
                  builder: (_) => PersonEditPage(personId: personId),
                ),
              );
              if (changed == true) {
                ref.invalidate(personDetailProvider(personId));
                ref.invalidate(personListProvider);
              }
            },
          ),
          // 删除入口放在详情页，而不是只在编辑页里。
          //
          // 用户反馈：「卡片点进来就能直接删，不用绕去编辑页」。
          // 详情页是查看这个人的主入口，删除属于「对这个人做什么」，
          // 放在这里比藏进编辑页更符合直觉。
          AppIconButton(
            assetPath: AppIcons.trash,
            semanticLabel: '删除',
            color: AppColors.danger,
            onPressed: () => _confirmDelete(context, ref),
          ),
        ],
      ),
      body: asyncPerson.when(
        data: (person) {
          if (person == null) {
            return const EmptyState(
              iconPath: AppIcons.user,
              title: '找不到这个人',
              description: '可能已被删除',
            );
          }
          return _buildContent(context, ref, person);
        },
        loading: () => const LoadingState(),
        error: (e, _) => ErrorState(
          message: '读取失败',
          onRetry: () => ref.invalidate(personDetailProvider(personId)),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, WidgetRef ref, Person person) {
    final days = BirthdayCalculator.daysUntil(
      month: person.birthMonth,
      day: person.birthDay,
    );
    final countdown = BirthdayCountdown.fromDays(days);

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      children: [
        const SizedBox(height: AppSpacing.lg),
        Center(
          child: AppAvatar(
            name: person.displayName,
            size: AppSizes.avatarLg,
            imagePath: person.avatarPath,
            imageUrl: person.avatarUrl,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Center(
          child: Text(
            person.displayName,
            style: AppTextStyles.h1,
            textAlign: TextAlign.center,
          ),
        ),
        if (person.originalName != null) ...[
          const SizedBox(height: AppSpacing.xxs),
          Center(
            child: Text(
              person.originalName!,
              style: AppTextStyles.caption,
              textAlign: TextAlign.center,
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.xxl),
        _buildCountdown(countdown),
        const SizedBox(height: AppSpacing.lg),
        _buildBirthdayInfo(person),
        if (person.note != null && person.note!.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          _buildNote(person.note!),
        ],
        const SizedBox(height: AppSpacing.xxl),
        Row(
          children: [
            Text('提醒', style: AppTextStyles.h3),
            const Spacer(),
            // 之前提醒时间无法修改，现在提供入口
            TextButton(
              onPressed: () => _editRules(context, person),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                '修改时间',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        _buildRules(ref, person),
        const SizedBox(height: AppSpacing.xxl),
      ],
    );
  }

  /// 倒计时（页面视觉焦点）。
  Widget _buildCountdown(BirthdayCountdown countdown) {
    final isToday = countdown.isToday;

    return Center(
      child: Column(
        children: [
          Text(
            isToday ? '今天生日' : '距下次生日',
            style: AppTextStyles.caption,
          ),
          const SizedBox(height: AppSpacing.sm),
          if (isToday)
            AppIcon(
              AppIcons.cake,
              size: 64,
              color: AppColors.primary,
              semanticLabel: '生日',
            )
          else
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  '${countdown.days}',
                  style: AppTextStyles.display.copyWith(
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Text('天', style: AppTextStyles.h3),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildBirthdayInfo(Person person) {
    final zodiac = BirthdayCalculator.zodiacSign(
      person.birthMonth,
      person.birthDay,
    );

    // 有出生年份时显示完整日期与年龄，
    // 否则只显示月日与星座（动漫角色多为无年份）。
    String label;
    if (person.birthYear != null) {
      final age = BirthdayCalculator.ageInYear(
        birthYear: person.birthYear!,
        birthMonth: person.birthMonth,
        birthDay: person.birthDay,
      );
      final nextAge = BirthdayCalculator.ageAtNextBirthday(
        birthYear: person.birthYear,
        birthMonth: person.birthMonth,
        birthDay: person.birthDay,
      );

      label = '${person.birthYear} 年 ${person.birthdayLabel}';
      if (age != null) {
        label += ' · 今年 $age 岁';
        if (nextAge != null && nextAge != age) {
          label += '（将满 $nextAge 岁）';
        }
      }
    } else {
      label = '${person.birthdayLabel} · $zodiac';
    }

    return Center(
      child: Text(
        label,
        style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _buildNote(String note) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Text(note, style: AppTextStyles.body),
    );
  }

  /// 打开提醒编辑页。
  Future<void> _editRules(BuildContext context, Person person) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ReminderEditPage(person: person),
      ),
    );
  }

  Widget _buildRules(WidgetRef ref, Person person) {
    final asyncRules = ref.watch(personRulesProvider(person.id));

    return asyncRules.when(
      data: (rules) {
        if (rules.isEmpty) {
          return Text('尚未设置提醒', style: AppTextStyles.caption);
        }
        return Column(
          children: [
            for (final rule in rules) _RuleTile(rule: rule),
          ],
        );
      },
      loading: () => const Padding(
        padding: EdgeInsets.all(AppSpacing.lg),
        child: LoadingState(message: ''),
      ),
      error: (_, __) => Text('读取提醒失败', style: AppTextStyles.caption),
    );
  }
}

/// 单条提醒规则展示。
class _RuleTile extends StatelessWidget {
  const _RuleTile({required this.rule});

  final ReminderRule rule;

  @override
  Widget build(BuildContext context) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: [
          AppIcon(
            AppIcons.bell,
            size: 18,
            color: rule.enabled
                ? AppColors.primary
                : AppColors.textDisabled,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              rule.label,
              style: AppTextStyles.body.copyWith(
                color: rule.enabled
                    ? AppColors.textPrimary
                    : AppColors.textDisabled,
              ),
            ),
          ),
          if (!rule.enabled)
            Text('已关闭', style: AppTextStyles.label),
        ],
      ),
    );
  }
}
