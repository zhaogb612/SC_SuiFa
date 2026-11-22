/// 隐私说明页。
///
/// 与引导流程中的隐私协议内容一致，但可从设置随时查阅。
library;

import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_icon.dart';

/// 隐私说明页。
class PrivacyPage extends StatelessWidget {
  /// 创建页面。
  const PrivacyPage({super.key});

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
        title: const Text('隐私说明'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.huge,
        ),
        children: const [
          _Section(
            title: '我们不收集任何个人信息',
            body: '岁笺没有账号系统，不要求你注册或登录，'
                '也不收集你的姓名、手机号、设备标识符或位置信息。',
          ),
          _Section(
            title: '你的数据保存在哪里',
            body: '所有生日、提醒与日记数据都保存在这台手机的本地存储中。'
                '我们没有服务器，你的数据不会离开这台设备。',
          ),
          _Section(
            title: '加密日记的特别说明',
            body: '如果你使用加密日记功能，日记内容会以加密形式存储。'
                '密码只有你知道，我们无法找回——'
                '忘记密码意味着永久丢失这些日记。',
          ),
          _Section(
            title: '何时会联网',
            body: '仅在两种情况下会访问网络：\n'
                '· 你搜索的角色不在本地数据集内时，会向 AniList 查询\n'
                '· 你主动点击「检查更新」时\n\n'
                '这两次请求都不包含任何可识别你身份的信息。',
          ),
          _Section(
            title: '第三方服务',
            body: '角色数据来自 AniList（anilist.co）。'
                '除此之外，应用未集成任何分析、广告或崩溃上报服务。',
          ),
          _Section(
            title: '你的权利',
            body: '你可以随时在设置中删除任意数据。'
                '卸载应用会一并删除全部本地数据，此操作不可恢复。',
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTextStyles.bodyStrong),
          const SizedBox(height: AppSpacing.xs),
          Text(
            body,
            style: AppTextStyles.body.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
