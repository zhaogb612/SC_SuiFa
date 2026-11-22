/// 权限与提醒设置页。
///
/// 设计依据 `docs/04-权限设计.md`：
/// - 每项权限独立开关
/// - 每项都有「为什么需要」与「关了会怎样」
/// - 被永久拒绝时引导跳转系统设置
///
/// **所有移除均为可选**：关掉任何一项，App 都仍可用。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/providers.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_icon.dart';
import '../../shared/widgets/app_widgets.dart';
import 'permission_providers.dart';

/// 权限中心页面。
class PermissionsPage extends ConsumerWidget {
  /// 创建页面。
  const PermissionsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
    final asyncStates = ref.watch(permissionStatesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('权限与提醒'),
        leading: AppIconButton(
          assetPath: AppIcons.arrowLeft,
          semanticLabel: '返回',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: ListView(
        children: [
          const SectionHeader('提醒'),
          ...asyncStates.when(
            data: (states) => _buildPermissionList(context, ref, states),
            loading: () => const [
              Padding(
                padding: EdgeInsets.all(AppSpacing.xxl),
                child: LoadingState(),
              ),
            ],
            error: (e, _) => [
              Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: ErrorState(
                  message: '读取权限状态失败',
                  onRetry: () => ref.invalidate(permissionStatesProvider),
                ),
              ),
            ],
          ),
          const Divider(),
          const SectionHeader('说明'),
          const _ExplanationCard(),
          const SizedBox(height: AppSpacing.lg),
          _buildTestSection(context, ref),
          const SizedBox(height: AppSpacing.xxl),
        ],
      ),
    );
  }

  /// 测试提醒区块。
  ///
  /// 用户反馈「改了提醒时间收不到」，很难等到真实生日验证。
  /// 这个按钮可立刻确认：权限、通知渠道、系统勿扰设置。
  Widget _buildTestSection(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('测试提醒', style: AppTextStyles.bodyStrong),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '点下面的按钮，几秒内应收到一条系统通知。'
              '它会同时重新排程所有提醒。',
              style: AppTextStyles.caption,
            ),
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _sendTest(context, ref),
                icon: const AppIcon(AppIcons.bell, size: 16),
                label: const Text('发送测试通知'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 重新排程并发一条测试通知。
  Future<void> _sendTest(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);

    final result = await ref.read(reminderServiceProvider).reschedule();

    if (!result.success) {
      messenger.showSnackBar(
        SnackBar(content: Text('排程失败：${result.error}')),
      );
      return;
    }

    final ok = await ref.read(reminderServiceProvider).sendTestNotification();

    messenger.showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? '已发送测试通知 · 当前排程 ${result.count} 条'
                  '（${result.exact ? '精确' : '非精确'}）'
              : '发送失败，请检查通知权限',
        ),
      ),
    );
  }

  List<Widget> _buildPermissionList(
    BuildContext context,
    WidgetRef ref,
    Map<AppPermission, PermissionState> states,
  ) {
    // 只展示与提醒相关的三项（生物识别归日记模块管）
    const reminderPermissions = [
      AppPermission.notification,
      AppPermission.exactAlarm,
      AppPermission.batteryOptimization,
    ];

    return [
      for (final permission in reminderPermissions)
        if (states[permission] != null)
          _PermissionTile(
            permission: permission,
            state: states[permission]!,
            onToggle: (value) => _handleToggle(ref, permission, value),
          ),
    ];
  }

  Future<void> _handleToggle(
    WidgetRef ref,
    AppPermission permission,
    bool desired,
  ) async {
    final service = ref.read(permissionServiceProvider);

    // 系统权限无法由应用主动撤销，只能引导去设置
    if (!desired) {
      await service.openSettings();
      ref.invalidate(permissionStatesProvider);
      return;
    }

    await service.request(permission);
    ref.invalidate(permissionStatesProvider);
  }
}

/// 单项权限的开关行。
class _PermissionTile extends StatelessWidget {
  const _PermissionTile({
    required this.permission,
    required this.state,
    required this.onToggle,
  });

  final AppPermission permission;
  final PermissionState state;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xxs),
            child: AppIcon(
              _iconFor(permission),
              size: 20,
              color: state.granted
                  ? AppColors.primary
                  : AppColors.textSecondary,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(permission.label, style: AppTextStyles.bodyStrong),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  permission.description,
                  style: AppTextStyles.caption,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  state.granted
                      ? '已开启'
                      : permission.degradedHint,
                  style: AppTextStyles.label.copyWith(
                    color: state.granted
                        ? AppColors.primary
                        : AppColors.textSecondary,
                  ),
                ),
                if (state.requiresSettings) ...[
                  const SizedBox(height: AppSpacing.sm),
                  TextButton(
                    onPressed: () => onToggle(true),
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text('去系统设置开启'),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Switch(
            value: state.granted,
            onChanged: onToggle,
          ),
        ],
      ),
    );
  }

  static String _iconFor(AppPermission permission) {
    return switch (permission) {
      AppPermission.notification => AppIcons.bell,
      AppPermission.exactAlarm => AppIcons.clock,
      AppPermission.batteryOptimization => AppIcons.battery,
      AppPermission.biometric => AppIcons.fingerprint,
    };
  }
}

/// 底部说明卡片：诚实告知限制。
class _ExplanationCard extends StatelessWidget {
  const _ExplanationCard();

  @override
  Widget build(BuildContext context) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('关于提醒的可靠性', style: AppTextStyles.bodyStrong),
            const SizedBox(height: AppSpacing.sm),
            Text(
              '所有权限都是可选的。即使全部关闭，你仍然可以正常查看生日与写日记，'
              '只是收不到提醒。',
              style: AppTextStyles.caption,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              '部分手机（小米、华为、OPPO、vivo 等）的系统会清理后台应用，'
              '这可能导致提醒不响。开启「后台可靠提醒」可大幅改善，'
              '但无法完全保证——这是系统限制，应用层面无法彻底解决。',
              style: AppTextStyles.caption,
            ),
          ],
        ),
      ),
    );
  }
}
