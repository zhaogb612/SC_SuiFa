/// 应用根 Widget。
///
/// 负责装配主题、路由。
/// `main.dart` 只做初始化，UI 树从这里开始。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';

/// 应用根组件。
class BirthdayBookApp extends ConsumerStatefulWidget {
  /// 创建应用根组件。
  const BirthdayBookApp({super.key});

  @override
  ConsumerState<BirthdayBookApp> createState() => _BirthdayBookAppState();
}

class _BirthdayBookAppState extends ConsumerState<BirthdayBookApp> {
  late final GoRouter _router = AppRouter.create();

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: '角色生日簿',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: _router,
      builder: (context, child) {
        // 限制系统字体缩放上限，避免极端设置下布局破坏。
        // 无障碍规范要求支持到 200%，此处保留该范围。
        final mediaQuery = MediaQuery.of(context);
        final scaler = mediaQuery.textScaler.clamp(
          minScaleFactor: 1.0,
          maxScaleFactor: 2.0,
        );
        return MediaQuery(
          data: mediaQuery.copyWith(textScaler: scaler),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
