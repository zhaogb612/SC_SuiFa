/// 首次启动引导流程编排。
///
/// 阶段：
///   1. 隐私政策（必须同意）
///   2. 功能导览（3 页静态介绍，可跳过）
///
/// 完成后进入主界面。
///
/// **关于聚光灯引导**：它需要指向真实控件，只能在主界面渲染后运行。
/// 因此聚光灯引导不在这里，而是在主界面里按需触发
/// （见 `guide_page.dart` 与首页的 GuideController）。
/// 这样用户第一次真的会点那个「+」按钮，而不是看一段动画。
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemNavigator;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_preferences.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_icon.dart';
import 'privacy_policy_page.dart';

/// 引导流程。
class OnboardingFlow extends StatefulWidget {
  /// 创建流程。
  const OnboardingFlow({required this.onComplete, super.key});

  /// 完成回调。
  final VoidCallback onComplete;

  @override
  State<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends State<OnboardingFlow> {
  /// 0 = 隐私政策，1 = 功能导览。
  int _stage = 0;

  @override
  Widget build(BuildContext context) {
    if (_stage == 0) {
      final palette = AppPalette.of(context);
      return PrivacyPolicyPage(
        showAgreeButton: true,
        onAgree: () {
          // 标记同意，然后进入导览
          final prefs = ProviderScope.containerOf(context)
              .read(appPreferencesProvider);
          prefs.setPrivacyAccepted();
          setState(() => _stage = 1);
        },
        onDecline: _showDeclineDialog,
      );
    }

    return _TourPage(onComplete: widget.onComplete);
  }

  void _showDeclineDialog() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('不同意隐私政策'),
        content: const Text(
          '岁笺需要你了解并同意隐私政策才能使用。\n'
          '如果不同意，应用将退出。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('返回阅读'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              SystemNavigator.pop();
            },
            style: TextButton.styleFrom(
              foregroundColor: AppPalette.of(context).danger,
            ),
            child: const Text('退出'),
          ),
        ],
      ),
    );
  }
}

/// 功能导览（3 页）。
class _TourPage extends StatefulWidget {
  const _TourPage({required this.onComplete});

  final VoidCallback onComplete;

  @override
  State<_TourPage> createState() => _TourPageState();
}

class _TourPageState extends State<_TourPage> {
  final _controller = PageController();
  int _page = 0;

  static const _steps = <_TourStep>[
    _TourStep(
      icon: AppIcons.cake,
      title: '记下重要的人',
      body: '搜索动漫角色，或手动录入身边人的生日。\n'
          '首页会按临近程度分好组，一眼看到还有几天。',
    ),
    _TourStep(
      icon: AppIcons.bell,
      title: '到日子会提醒你',
      body: '默认在生日前 3 天和当天上午 9 点提醒。\n'
          '提醒时间可以自己改，也能完全关闭。',
    ),
    _TourStep(
      icon: AppIcons.lock,
      title: '写点只给自己看的话',
      body: '普通日记随手记。\n'
          '不想被别人看到的，放进加密日记，用密码锁起来。',
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Column(
          children: [
            // 右上角跳过
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(
                  right: AppSpacing.lg,
                  top: AppSpacing.md,
                ),
                child: TextButton(
                  onPressed: widget.onComplete,
                  child: Text(
                    '跳过',
                    style: AppTextStyles.caption.copyWith(
                      color: palette.textTertiary,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _steps.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (context, i) => _StepView(step: _steps[i]),
              ),
            ),
            // 圆点指示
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
                      color: i == _page ? palette.primary : palette.hairline,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        final palette = AppPalette.of(context);
                        if (_page < _steps.length - 1) {
                          _controller.nextPage(
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeOutCubic,
                          );
                        } else {
                          widget.onComplete();
                        }
                      },
                      child: Text(
                        _page == _steps.length - 1 ? '开始使用' : '下一步',
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '进入后还有一步操作指引',
                    style: AppTextStyles.label.copyWith(
                      color: palette.textDisabled,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TourStep {
  const _TourStep({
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

  final _TourStep step;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              color: palette.primarySoft,
              borderRadius: BorderRadius.circular(AppRadius.xl),
            ),
            child: Center(
              child: AppIcon(
                step.icon,
                size: 44,
                color: palette.primary,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xxl),
          Text(
            step.title,
            style: AppTextStyles.h1.copyWith(color: palette.ink),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            step.body,
            style: AppTextStyles.body.copyWith(
              color: palette.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
