/// 应用路由表与主框架。
///
/// 三个 Tab（生日簿 / 日记 / 设置）使用 [StatefulShellRoute]，
/// 各自保留独立的导航栈。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/home/add_person_page.dart';
import '../../features/diary/diary_page.dart';
import '../../features/calendar/calendar_page.dart';
import '../../features/memo/memo_page.dart';
import '../../features/home/home_page.dart';
import '../../features/home/home_providers.dart';
import '../providers.dart';
import '../../features/home/person_detail_page.dart';
import '../../features/home/person_edit_page.dart';
import '../../features/settings/permissions_page.dart';
import '../../features/settings/settings_page.dart';
import '../constants/app_colors.dart';
import '../../shared/widgets/app_icon.dart';

/// 路由路径常量。
abstract final class AppRoutes {
  /// 首页（生日簿）。
  static const String home = '/';

  /// 添加人物。
  static const String addPerson = '/add';

  /// 人物详情。
  static const String personDetail = '/person/:id';

  /// 编辑人物。
  static const String personEdit = '/person/:id/edit';

  /// 日记列表。
  static const String diary = '/diary';

  /// 备忘录。
  static const String memo = '/memo';

  /// 日历。
  static const String calendar = '/calendar';

  /// 设置。
  static const String settings = '/settings';

  /// 权限中心。
  static const String permissions = '/settings/permissions';

  /// 拼接人物详情路径。
  static String personDetailOf(int id) => '/person/$id';

  /// 拼接人物编辑路径。
  static String personEditOf(int id) => '/person/$id/edit';
}

/// 路由构建。
abstract final class AppRouter {
  /// 创建路由实例。
  ///
  /// 使用 [StatefulShellRoute] 让三个 Tab 各自保留独立导航栈。
  static GoRouter create() {
    return GoRouter(
      initialLocation: AppRoutes.home,
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) =>
              AppShell(navigationShell: navigationShell),
          branches: [
            // ── Tab 1：生日簿 ────────────────────────────────
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.home,
                  builder: (context, state) => HomePage(
                    onAddPerson: () => context.push(AppRoutes.addPerson),
                    onOpenPerson: (id) =>
                        context.push(AppRoutes.personDetailOf(id)),
                    // 今日卡片：点进去看当天寿星的详情。
                    //
                    // ⚠️ 这里之前**没有传**，onOpenToday 是 null，
                    // 导致用户点卡片完全没反应。
                    // 现在无论几人过生日，都跳到第一个人的详情页
                    // （今日卡片本身是概览，具体操作在详情页里做）。
                    onOpenToday: () {
                      final container = ProviderScope.containerOf(context);
                      final today =
                          container.read(todayPersonsProvider).asData?.value ??
                              const [];
                      if (today.isEmpty) return;
                      context.push(AppRoutes.personDetailOf(today.first.id));
                    },
                    onRemovePerson: (id) async {
                      final container = ProviderScope.containerOf(context);
                      await container
                          .read(personRepositoryProvider)
                          .delete(id);
                    },
                  ),
                  routes: [
                    GoRoute(
                      path: 'add',
                      builder: (context, state) => const AddPersonPage(),
                    ),
                    GoRoute(
                      path: 'person/:id',
                      builder: (context, state) => PersonDetailPage(
                        personId: int.parse(state.pathParameters['id']!),
                      ),
                      routes: [
                        GoRoute(
                          path: 'edit',
                          builder: (context, state) => PersonEditPage(
                            personId:
                                int.parse(state.pathParameters['id']!),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),

            // ── Tab 2：日记（P5 待实现）────────────────────
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.diary,
                  builder: (context, state) => const DiaryPage(),
                ),
              ],
            ),

            // ── Tab 3：备忘录 ───────────────────────────────
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.memo,
                  builder: (context, state) => const MemoPage(),
                ),
              ],
            ),

            // ── Tab 4：日历 ─────────────────────────────────
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.calendar,
                  builder: (context, state) => const CalendarPage(),
                ),
              ],
            ),

            // ── Tab 5：设置 ─────────────────────────────────
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.settings,
                  builder: (context, state) => const SettingsPage(),
                  routes: [
                    GoRoute(
                      path: 'permissions',
                      builder: (context, state) =>
                          const PermissionsPage(),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
      errorBuilder: (context, state) =>
          _PlaceholderPage(title: '页面不存在\n${state.uri}'),
    );
  }
}

/// 占位页面（P5 完成后移除）。
class _PlaceholderPage extends StatelessWidget {
  const _PlaceholderPage({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppIcon(AppIcons.notebook, size: 64),
            const SizedBox(height: 16),
            Text(title, style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: 8),
            Text(
              '即将支持',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

/// 底部导航框架。
///
/// 用 [StatefulShellRoute] 让三个 Tab 各自保留导航栈——
/// 例如在生日簿里点进详情后切到设置，再切回来仍在详情页。
class AppShell extends StatelessWidget {
  /// 创建框架。
  const AppShell({required this.navigationShell, super.key});

  /// 导航状态。
  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (index) {
          // initialLocation: true 表示再次点击当前 Tab 时回到根页面
          navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          );
        },
        destinations: [
          NavigationDestination(
            icon: AppIcon(AppIcons.cake, size: 24),
            selectedIcon: AppIcon(
              AppIcons.cake,
              size: 24,
              color: AppColors.primary,
            ),
            label: '生日簿',
          ),
          NavigationDestination(
            icon: AppIcon(AppIcons.diaryBook, size: 24),
            selectedIcon: AppIcon(
              AppIcons.diaryBook,
              size: 24,
              color: AppColors.primary,
            ),
            label: '日记',
          ),
          NavigationDestination(
            icon: AppIcon(AppIcons.memoList, size: 24),
            selectedIcon: AppIcon(
              AppIcons.memoList,
              size: 24,
              color: AppColors.primary,
            ),
            label: '备忘录',
          ),
          NavigationDestination(
            icon: AppIcon(AppIcons.calendar, size: 24),
            selectedIcon: AppIcon(
              AppIcons.calendar,
              size: 24,
              color: AppColors.primary,
            ),
            label: '日历',
          ),
          NavigationDestination(
            icon: AppIcon(AppIcons.settings, size: 24),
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
