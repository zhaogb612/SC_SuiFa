/// 首次启动引导：隐私协议 + 功能导览。
///
/// ═══════════════════════════════════════════════════════════════
///  为什么需要
/// ═══════════════════════════════════════════════════════════════
///
/// 1. **合规**：应用商店（含 Google Play、国内各渠道）要求
///    在收集或处理任何数据前展示隐私政策并获得同意。
///    即使本应用不联网收集数据，仍需明确告知用户数据的处理方式。
///
/// 2. **体验**：新用户打开应用看到空列表会不知所措，
///    一段简短的功能导览能显著降低理解成本。
///
/// ═══════════════════════════════════════════════════════════════
///  流程
/// ═══════════════════════════════════════════════════════════════
///
///   [隐私协议]  →  同意后  →  [功能导览 3 页]  →  进入首页
///        ↓ 拒绝
///    退出应用
///
/// 协议同意状态持久化到 SharedPreferences，之后不再展示。
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemNavigator;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_icon.dart';

/// 引导流程完成后回调。
typedef OnboardingComplete = void Function();

/// 首次启动引导。
class OnboardingPage extends ConsumerStatefulWidget {
  /// 创建引导页。
  const OnboardingPage({required this.onComplete, super.key});

  /// 完成引导后的回调。
  final OnboardingComplete onComplete;

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  /// 当前阶段：0 = 隐私协议，1 = 功能导览。
  int _stage = 0;

  /// 导览页索引。
  final _pageController = PageController();
  int _page = 0;

  /// 是否已滚动到协议底部（未读完不允许同意）。
  ///
  /// 这是很多应用的做法，避免用户在完全不知情的情况下点同意。
  /// 但协议很短，实际上滚一下就到底，不会造成困扰。
  bool _scrolledToBottom = false;

  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    // 若内容不超出屏幕，直接视为已读
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scrollController.hasClients) {
        if (_scrollController.position.maxScrollExtent <= 0) {
          setState(() => _scrolledToBottom = true);
        }
      }
    });
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 24 && !_scrolledToBottom) {
      setState(() => _scrolledToBottom = true);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: _stage == 0 ? _buildPrivacy() : _buildTour(),
      ),
    );
  }

  // ────────────────────────────────────────────────────────────
  //  阶段一：隐私协议
  // ────────────────────────────────────────────────────────────

  Widget _buildPrivacy() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.xl,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('隐私说明', style: AppTextStyles.h1),
              const SizedBox(height: AppSpacing.xs),
              Text(
                '在使用岁笺之前，请先了解我们如何处理你的数据',
                style: AppTextStyles.caption,
              ),
            ],
          ),
        ),
        Expanded(
          child: Scrollbar(
            controller: _scrollController,
            child: SingleChildScrollView(
              controller: _scrollController,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _PrivacySection(
                    title: '我们不收集任何个人信息',
                    body: '岁笺没有账号系统，不要求你注册或登录，'
                        '也不收集你的姓名、手机号、设备标识符或位置信息。',
                  ),
                  const _PrivacySection(
                    title: '你的数据保存在哪里',
                    body: '所有生日、提醒与日记数据都保存在这台手机的本地存储中。'
                        '我们没有服务器，你的数据不会离开这台设备。',
                  ),
                  const _PrivacySection(
                    title: '加密日记的特别说明',
                    body: '如果你使用加密日记功能，日记内容会以加密形式存储。'
                        '密码只有你知道，我们无法找回——'
                        '忘记密码意味着永久丢失这些日记。',
                  ),
                  const _PrivacySection(
                    title: '何时会联网',
                    body: '仅在两种情况下会访问网络：\n'
                        '· 你搜索的角色不在本地数据集内时，会向 AniList 查询\n'
                        '· 你主动点击「检查更新」时\n\n'
                        '这两次请求都不包含任何可识别你身份的信息。',
                  ),
                  const _PrivacySection(
                    title: '第三方服务',
                    body: '角色数据来自 AniList（anilist.co）。'
                        '除此之外，应用未集成任何分析、广告或崩溃上报服务。',
                  ),
                  const _PrivacySection(
                    title: '你的权利',
                    body: '你可以随时在设置中删除任意数据。'
                        '卸载应用会一并删除全部本地数据，'
                        '此操作不可恢复。',
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                  Center(
                    child: Text(
                      '以上内容即构成完整的隐私政策',
                      style: AppTextStyles.label.copyWith(
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                ],
              ),
            ),
          ),
        ),
        _buildPrivacyActions(),
      ],
    );
  }

  Widget _buildPrivacyActions() {
    return Container(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: AppColors.hairline),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      child: Column(
        children: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _scrolledToBottom
                  ? () => setState(() => _stage = 1)
                  : null,
              child: Text(
                _scrolledToBottom ? '同意并继续' : '请向下滑动阅读',
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: _showDeclineDialog,
              child: Text(
                '不同意',
                style: AppTextStyles.body.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showDeclineDialog() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('不同意隐私说明'),
        content: const Text(
          '岁笺需要你了解并同意上述数据说明才能使用。'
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
              // 退出应用。
              // 用 SystemNavigator.pop 而非 exit(0)——
              // 后者会跳过生命周期回调，在部分机型上表现异常。
              SystemNavigator.pop();
            },
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('退出'),
          ),
        ],
      ),
    );
  }

  // ────────────────────────────────────────────────────────────
  //  阶段二：功能导览
  // ────────────────────────────────────────────────────────────

  static const _tourPages = <_TourStep>[
    _TourStep(
      icon: AppIcons.cake,
      title: '记下重要的人',
      body: '搜索动漫角色，或手动录入身边人的生日。\n'
          '首页会按临近程度排好，一眼看到还有几天。',
    ),
    _TourStep(
      icon: AppIcons.bell,
      title: '到日子会提醒你',
      body: '默认在生日前 3 天和当天上午 9 点提醒。\n'
          '可以按需要调整，也可以完全关闭。',
    ),
    _TourStep(
      icon: AppIcons.lock,
      title: '写点只给自己看的话',
      body: '普通日记随手记。\n'
          '不想被别人看到的，放进加密日记，用密码锁起来。',
    ),
  ];

  Widget _buildTour() {
    return Column(
      children: [
        Expanded(
          child: PageView.builder(
            controller: _pageController,
            itemCount: _tourPages.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (context, i) => _TourPage(step: _tourPages[i]),
          ),
        ),
        _buildTourDots(),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: Column(
            children: [
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _nextOrFinish,
                  child: Text(
                    _page == _tourPages.length - 1 ? '开始使用' : '下一步',
                  ),
                ),
              ),
              if (_page < _tourPages.length - 1) ...[
                const SizedBox(height: AppSpacing.xs),
                TextButton(
                  onPressed: widget.onComplete,
                  child: Text(
                    '跳过',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.textTertiary,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTourDots() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < _tourPages.length; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == _page ? 18 : 6,
            height: 6,
            decoration: BoxDecoration(
              color: i == _page ? AppColors.primary : AppColors.hairline,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
      ],
    );
  }

  void _nextOrFinish() {
    if (_page < _tourPages.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    } else {
      widget.onComplete();
    }
  }
}

/// 隐私说明的一节。
class _PrivacySection extends StatelessWidget {
  const _PrivacySection({required this.title, required this.body});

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

/// 一个导览步骤。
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

/// 单页导览。
class _TourPage extends StatelessWidget {
  const _TourPage({required this.step});

  final _TourStep step;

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
