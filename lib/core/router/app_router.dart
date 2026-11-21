/// 应用路由表。
///
/// 使用 go_router 的声明式路由。
///
/// 路由命名约定：路径使用 kebab-case，名称使用 camelCase。
/// 页面跳转统一通过 [AppRoutes] 常量与 [AppRouter] 完成。
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/home/home_page.dart';
import '../../features/settings/permissions_page.dart';

/// 路由路径常量。
abstract final class AppRoutes {
  /// 首页（生日簿）。
  static const String home = '/';

  /// 人物详情。
  static const String personDetail = '/person/:id';

  /// 新增人物。
  static const String personCreate = '/person/new';

  /// 编辑人物。
  static const String personEdit = '/person/:id/edit';

  /// 搜索角色。
  static const String search = '/search';

  /// 日记列表。
  static const String diary = '/diary';

  /// 日记编辑。
  static const String diaryEdit = '/diary/:id/edit';

  /// 设置。
  static const String settings = '/settings';

  /// 权限中心。
  static const String permissions = '/settings/permissions';

  /// 拼接人物详情路径。
  static String personDetailOf(int id) => '/person/$id';

  /// 拼接人物编辑路径。
  static String personEditOf(int id) => '/person/$id/edit';
}

/// 路由构建器。
///
/// 顶部导航（3 个 Tab）使用 go_router 的 StatefulShellRoute，
/// 以保留各 Tab 的独立导航栈。
abstract final class AppRouter {
  /// 创建路由实例。
  ///
  /// 各 Tab 的页面在 P3 后续阶段补齐；
  /// 当前首页已实现，其余为占位。
  static GoRouter create() {
    return GoRouter(
      initialLocation: AppRoutes.home,
      routes: [
        GoRoute(
          path: AppRoutes.home,
          name: 'home',
          builder: (context, state) => HomePage(
            onAddPerson: () => context.push(AppRoutes.search),
            onOpenPerson: (id) =>
                context.push(AppRoutes.personDetailOf(id)),
          ),
          routes: [
            GoRoute(
              path: 'person/new',
              name: 'personCreate',
              builder: (context, state) => const _PlaceholderPage(
                title: '添加人物',
              ),
            ),
            GoRoute(
              path: 'person/:id',
              name: 'personDetail',
              builder: (context, state) => _PlaceholderPage(
                title: '人物详情 #${state.pathParameters['id']}',
              ),
              routes: [
                GoRoute(
                  path: 'edit',
                  name: 'personEdit',
                  builder: (context, state) => _PlaceholderPage(
                    title: '编辑人物 #${state.pathParameters['id']}',
                  ),
                ),
              ],
            ),
            GoRoute(
              path: 'search',
              name: 'search',
              builder: (context, state) =>
                  const _PlaceholderPage(title: '搜索角色'),
            ),
          ],
        ),
        GoRoute(
          path: AppRoutes.diary,
          name: 'diary',
          builder: (context, state) =>
              const _PlaceholderPage(title: '日记'),
          routes: [
            GoRoute(
              path: ':id/edit',
              name: 'diaryEdit',
              builder: (context, state) => _PlaceholderPage(
                title: '编辑日记 #${state.pathParameters['id']}',
              ),
            ),
          ],
        ),
        GoRoute(
          path: AppRoutes.settings,
          name: 'settings',
          builder: (context, state) =>
              const _PlaceholderPage(title: '设置'),
          routes: [
            GoRoute(
              path: 'permissions',
              name: 'permissions',
              builder: (context, state) => const PermissionsPage(),
            ),
          ],
        ),
      ],
      errorBuilder: (context, state) =>
          _PlaceholderPage(title: '页面不存在\n${state.uri}'),
    );
  }
}

/// 占位页面。P3 阶段会被真实页面替换。
class _PlaceholderPage extends StatelessWidget {
  const _PlaceholderPage({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Text(
          title,
          style: Theme.of(context).textTheme.bodyLarge,
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
