/// 「使用引导」的独立页面（从设置进入）。
///
/// 与首次启动的引导内容一致，但不需要隐私协议那一步，
/// 且完成后直接返回设置页。
library;

import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_icon.dart';

/// 功能导览（独立页）。
class OnboardingPageView extends StatefulWidget {
  /// 创建页面。
  const OnboardingPageView({super.key});

  @override
  State<OnboardingPageView> createState() => _OnboardingPageViewState();
}

class _OnboardingPageViewState extends State<OnboardingPageView> {
  final _controller = PageController();
  int _page = 0;

  static const _steps = <_Step>[
    _Step(
      icon: AppIcons.cake,
      title: '记下重要的人',
      body: '搜索动漫角色，或手动录入身边人的生日。\n'
          '首页会按临近程度排好，一眼看到还有几天。',
    ),
    _Step(
      icon: AppIcons.bell,
      title: '到日子会提醒你',
      body: '默认在生日前 3 天和当天上午 9 点提醒。\n'
          '可以按需要调整，也可以完全关闭。',
    ),
    _Step(
      icon: AppIcons.lock,
      title: '写点只给自己看的话',
      body: '普通日记随手记。\n'
          '不想被别人看到的，放进加密日记，用密码锁起来。',
    ),
    _Step(
      icon: AppIcons.shield,
      title: '数据只属于你',
      body: '没有账号，没有云端。\n'
          '所有内容都保存在这台手机上，可随时导出备份。',
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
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
        title: const Text('使用引导'),
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _controller,
              itemCount: _steps.length,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (context, i) => _StepView(step: _steps[i]),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < _steps.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == _page ? 18 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: i == _page
                        ? AppColors.primary
                        : AppColors.hairline,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  if (_page < _steps.length - 1) {
                    _controller.nextPage(
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOutCubic,
                    );
                  } else {
                    Navigator.of(context).pop();
                  }
                },
                child: Text(_page == _steps.length - 1 ? '知道了' : '下一步'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Step {
  const _Step({
    required this.icon,
    required this.title,
    required this.body,
  });

  final String icon;
  final String title;
  final String body;
}

class _StepView extends StatelessWidget {
  const _StepView({required this.step});

  final _Step step;

  @override
  Widget build(BuildContext context) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(AppRadius.xl),
            ),
            child: Center(
              child: AppIcon(
                step.icon,
                size: 44,
                color: AppColors.primary,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xxl),
          Text(
            step.title,
            style: AppTextStyles.h1,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            step.body,
            style: AppTextStyles.body.copyWith(
              color: AppColors.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
