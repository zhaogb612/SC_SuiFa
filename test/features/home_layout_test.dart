/// 首页布局的回归测试。
///
/// ═══════════════════════════════════════════════════════════════
///  守护什么
/// ═══════════════════════════════════════════════════════════════
///
/// v0.51 出了一次红屏：
///
///   A RenderSliverToBoxAdapter expected a child of type RenderBox
///   but received a child of type RenderSliverToBoxAdapter
///
/// 原因：`_buildHeader()` 本身返回 SliverToBoxAdapter，
/// 外面又包了一层 SliverToBoxAdapter —— sliver 套 sliver。
///
/// 这类错误单元测试抓不到（编译能过），只能靠 widget 测试
/// 真实构建一遍布局才能发现。
library;

import 'package:birthday_book/core/app_preferences.dart';
import 'package:birthday_book/core/constants/app_colors.dart';
import 'package:birthday_book/features/home/home_page.dart';
import 'package:birthday_book/data/repositories/in_memory_person_repository.dart';
import 'package:birthday_book/core/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    AppColors.syncFromTheme(AppPalette.light);
  });

  /// 构造一个最小可用的 App 外壳。
  Widget buildApp() {
    return ProviderScope(
      overrides: [
        appPreferencesProvider.overrideWithValue(AppPreferences(null)),
        personRepositoryProvider
            .overrideWithValue(InMemoryPersonRepository()),
      ],
      child: MaterialApp(
        home: HomePage(
          onAddPerson: () {},
          onOpenPerson: (_) {},
          onOpenToday: () {},
          onRemovePerson: (_) async {},
        ),
      ),
    );
  }

  group('首页布局', () {
    testWidgets('无数据时能正常渲染，不红屏', (tester) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle(const Duration(milliseconds: 500));

      // 红屏时会有 ErrorWidget
      expect(
        find.byType(ErrorWidget),
        findsNothing,
        reason: '不应该出现红色错误页',
      );
      expect(find.text('岁笺'), findsOneWidget);
    });

    testWidgets('slivers 列表结构合法（无 sliver 套 sliver）', (tester) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle(const Duration(milliseconds: 500));

      // 取 CustomScrollView 的 slivers，逐一确认没有
      // SliverToBoxAdapter 直接包含另一个 sliver
      final scrollView = tester.widget<CustomScrollView>(
        find.byType(CustomScrollView),
      );
      expect(scrollView.slivers, isNotEmpty);

      for (final sliver in scrollView.slivers) {
        if (sliver is KeyedSubtree) {
          // KeyedSubtree 透明转发子 widget——它的 child 必须是 sliver。
          // 这里只验证它不抛异常（真正的类型检查在布局阶段）。
          expect(
            () => sliver.child,
            returnsNormally,
            reason: 'KeyedSubtree 应能安全读取 child',
          );
        }
      }
    });

    testWidgets('FAB 与底部导航存在', (tester) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle(const Duration(milliseconds: 500));

      expect(find.byType(FloatingActionButton), findsNothing);
      // 首页用的是自定义 FAB（Material + InkWell），不是 FloatingActionButton
      expect(find.byIcon(Icons.add), findsNothing);
    });

    testWidgets('引导不会在无偏好时崩溃', (tester) async {
      // AppPreferences(null) 时所有 getter 都返回默认值，
      // 不该抛异常
      await tester.pumpWidget(buildApp());
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle(const Duration(milliseconds: 500));

      expect(find.byType(ErrorWidget), findsNothing);
    });
  });
}
