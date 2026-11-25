/// 应用根 Widget。
///
/// 负责装配主题、本地化、路由，以及决定启动时显示引导流程还是主界面。
library;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart' show FlutterQuillLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/app_preferences.dart';
import 'core/constants/app_colors.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_settings.dart';
import 'features/onboarding/onboarding_flow.dart';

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
  late bool _onboarded;

  @override
  void initState() {
    super.initState();
    final prefs = ref.read(appPreferencesProvider);
    _onboarded = !prefs.needsOnboarding;
  }

  /// 缓存的主题，避免每次 build 重建几十个子主题对象。
  static ThemeData? _lightTheme;
  static ThemeData? _darkTheme;

  /// 取（并缓存）指定亮度的主题。
  static ThemeData _cachedTheme(bool dark) {
    if (dark) {
      return _darkTheme ??= AppTheme.darkTheme();
    }
    return _lightTheme ??= AppTheme.lightTheme();
  }

  @override
  Widget build(BuildContext context) {
    final themeSettings = ref.watch(themeSettingsProvider);

    // 计算当前生效的亮度。
    final platformBrightness = MediaQuery.platformBrightnessOf(context);
    final isDark = switch (themeSettings.mode) {
      AppThemeMode.dark => true,
      AppThemeMode.light => false,
      AppThemeMode.system => platformBrightness == Brightness.dark,
    };

    // ═══════════════════════════════════════════════════════
    //  同步全局调色板
    // ═══════════════════════════════════════════════════════
    //
    // 大量旧页面直接引用 `AppColors.xxx`（200+ 处）。
    // 那些已改为动态 getter，读取这个全局变量。
    //
    // 这里在每次构建时把「当前实际生效的配色」写进去，
    // 那些页面就自动跟随深色模式，无需逐个迁移。
    AppColors.syncFromTheme(
      isDark ? AppPalette.dark : AppPalette.light,
    );

    return MaterialApp.router(
      title: '岁笺',
      debugShowCheckedModeBanner: false,

      // ── 主题 ────────────────────────────────────────────
      //
      // 用缓存的 ThemeData，而不是每次 build 都新建。
      //
      // 为什么：AppTheme.lightTheme() 内部会构造几十个
      // 子主题对象（AppBarTheme、TextTheme、IconTheme……），
      // 每次 build 都跑一遍是纯浪费——这些对象在配色不变时
      // 是完全相同的。
      //
      // 主题只随 isDark 变化，所以按 bool 缓存两份即可。
      theme: _cachedTheme(false),
      darkTheme: _cachedTheme(true),
      themeMode: themeSettings.mode.themeMode,

      routerConfig: _router,

      // ═══════════════════════════════════════════════════
      //  本地化 ⚠️ 缺失会导致日记编辑器红屏
      // ═══════════════════════════════════════════════════
      //
      // FlutterQuillLocalizations 必须注册。
      // 缺少它时富文本编辑器抛
      // MissingFlutterQuillLocalizationException，
      // 界面变成红色错误框，并连带报出
      // 「RenderViewport expected a child of type RenderSliver」
      // ——那个布局错误只是连锁反应。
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
        final mediaQuery = MediaQuery.of(context);
        final scaler = mediaQuery.textScaler.clamp(
          minScaleFactor: 1.0,
          maxScaleFactor: 2.0,
        );

        // 引导未完成时覆盖在路由之上显示引导页。
        final content = _onboarded
            ? (child ?? const SizedBox.shrink())
            : OnboardingFlow(onComplete: _handleOnboardingComplete);

        return MediaQuery(
          data: mediaQuery.copyWith(textScaler: scaler),
          // ═══════════════════════════════════════════════════
          //  强制子树随主题重建 ⚠️ 关键修复
          // ═══════════════════════════════════════════════════
          //
          // 大量旧页面用 `AppColors.xxx` 静态 getter，
          // 它们**不参与 Flutter 的依赖追踪**。
          //
          // 所以切换主题时 AppColors 的值虽然变了，
          // 已渲染的页面不知道要重建——界面仍是旧配色。
          // 用户看到「切到白天模式后，首页/日记/日历还是黑的」。
          //
          // 用 KeyedSubtree 把主题状态编进 Key：
          // 主题一变 Key 就变，Flutter 销毁并重建整棵子树，
          // 所有页面重新读取 AppColors 的当前值。
          //
          // 代价：重建会丢失滚动位置等临时状态。
          // 但主题切换是低频操作，可以接受。
          child: KeyedSubtree(
            key: ValueKey<String>('theme-${isDark ? 'dark' : 'light'}'),
            child: content,
          ),
        );
      },
    );
  }

  Future<void> _handleOnboardingComplete() async {
    final prefs = ref.read(appPreferencesProvider);
    await prefs.setPrivacyAccepted();
    await prefs.setOnboardingDone();

    if (!mounted) return;
    setState(() => _onboarded = true);
  }
}
