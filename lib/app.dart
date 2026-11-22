/// 应用根 Widget。
///
/// 负责装配主题、路由，以及决定启动时显示引导流程还是主界面。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart' show FlutterQuillLocalizations;

import 'core/app_preferences.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/onboarding/onboarding_page.dart';

/// 应用根组件。
class BirthdayBookApp extends ConsumerStatefulWidget {
  /// 创建应用根组件。
  const BirthdayBookApp({super.key});

  @override
  ConsumerState<BirthdayBookApp> createState() => _BirthdayBookAppState();
}

class _BirthdayBookAppState extends ConsumerState<BirthdayBookApp> {
  late final GoRouter _router = AppRouter.create();

  /// 是否已完成引导。
  ///
  /// 用 State 而非 Provider，是因为引导完成需要立即重建，
  /// 且此后不再变化。用 Provider 会让「完成后如何刷新」
  /// 变复杂——需要 invalidate 或依赖 SharedPreferences 的流。
  late bool _onboarded;

  @override
  void initState() {
    super.initState();
    final prefs = ref.read(appPreferencesProvider);
    _onboarded = !prefs.needsOnboarding;
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: '岁笺',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: _router,

      // ═══════════════════════════════════════════════════
      //  本地化 ⚠️ 缺失会导致日记编辑器红屏
      // ═══════════════════════════════════════════════════
      //
      // FlutterQuillLocalizations 必须注册，否则富文本编辑器
      // 一渲染就抛 MissingFlutterQuillLocalizationException，
      // 连带报出「RenderViewport expected a child of type
      // RenderSliver」——那个布局错误只是连锁反应。
      localizationsDelegates: const [
        FlutterQuillLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('zh', 'CN'),
        Locale('en'),
      ],
      locale: const Locale('zh', 'CN'),
      builder: (context, child) {
        // 限制系统字体缩放上限，避免极端设置下布局破坏。
        // 无障碍规范要求支持到 200%，此处保留该范围。
        final mediaQuery = MediaQuery.of(context);
        final scaler = mediaQuery.textScaler.clamp(
          minScaleFactor: 1.0,
          maxScaleFactor: 2.0,
        );

        // 引导未完成时，覆盖在路由之上显示引导页。
        // 这样无需为引导单独建路由，也不会影响已配置的路由表。
        final content = _onboarded
            ? (child ?? const SizedBox.shrink())
            : OnboardingPage(onComplete: _handleOnboardingComplete);

        return MediaQuery(
          data: mediaQuery.copyWith(textScaler: scaler),
          child: content,
        );
      },
    );
  }

  Future<void> _handleOnboardingComplete() async {
    final prefs = ref.read(appPreferencesProvider);

    // 隐私协议在阶段一结束时已标记，这里补标导览完成。
    await prefs.setPrivacyAccepted();
    await prefs.setOnboardingDone();

    if (!mounted) return;
    setState(() => _onboarded = true);
  }
}
