/// 底部导航框架。
///
/// ═══════════════════════════════════════════════════════════════
///  职责
/// ═══════════════════════════════════════════════════════════════
///
/// 承载五个 Tab（生日簿 / 日记 / 备忘录 / 日历 / 设置），
/// 用 [StatefulShellRoute] 让各自保留独立导航栈——
/// 例如在生日簿里点进详情后切到设置，再切回来仍在详情页。
///
/// 为什么从 StatelessWidget 改成 StatefulWidget：
/// 之前为了支持新手引导的 Tab 切换，需要监听通知并 setState。
/// 引导功能已移除（用户决定不做），但保留 StatefulWidget
/// 没有坏处，将来加类似「跳转到某 Tab」的需求可以直接用。
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../shared/widgets/app_icon.dart';
import '../constants/app_colors.dart';

/// 底部导航框架。
class AppShell extends StatefulWidget {
  /// 创建框架。
  const AppShell({required this.navigationShell, super.key});

  /// 导航状态。
  final StatefulNavigationShell navigationShell;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);

    return Scaffold(
      body: widget.navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: widget.navigationShell.currentIndex,
        onDestinationSelected: (index) {
          // initialLocation: true 表示再次点击当前 Tab 时回到根页面
          widget.navigationShell.goBranch(
            index,
            initialLocation: index == widget.navigationShell.currentIndex,
          );
        },
        destinations: [
          NavigationDestination(
            icon: const AppIcon(AppIcons.cake, size: 24),
            selectedIcon: AppIcon(
              AppIcons.cake,
              size: 24,
              color: AppColors.primary,
            ),
            label: '生日簿',
          ),
          NavigationDestination(
            icon: const AppIcon(AppIcons.diaryBook, size: 24),
            selectedIcon: AppIcon(
              AppIcons.diaryBook,
              size: 24,
              color: AppColors.primary,
            ),
            label: '日记',
          ),
          NavigationDestination(
            icon: const AppIcon(AppIcons.memoList, size: 24),
            selectedIcon: AppIcon(
              AppIcons.memoList,
              size: 24,
              color: AppColors.primary,
            ),
            label: '备忘录',
          ),
          NavigationDestination(
            icon: const AppIcon(AppIcons.calendar, size: 24),
            selectedIcon: AppIcon(
              AppIcons.calendar,
              size: 24,
              color: AppColors.primary,
            ),
            label: '日历',
          ),
          NavigationDestination(
            icon: const AppIcon(AppIcons.settings, size: 24),
            selectedIcon: AppIcon(
              AppIcons.settings,
              size: 24,
              color: AppColors.primary,
            ),
            label: '设置',
          ),
        ],
      ),
    );
  }
}
