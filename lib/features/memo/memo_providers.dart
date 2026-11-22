/// 备忘录的 Provider。
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/memo_repository.dart';
import '../../domain/models/memo.dart';

/// 备忘录仓储。
///
/// 在 `main()` 中通过 override 注入。
/// 未注入时返回空的降级实现——应用正常启动，只是备忘录为空。
final memoRepositoryProvider = Provider<MemoRepository>((ref) {
  return const _EmptyMemoRepository();
});

/// 全部备忘录（响应式）。
final memoListProvider = StreamProvider<List<Memo>>((ref) {
  return ref.watch(memoRepositoryProvider).watchAll();
});

/// 筛选条件。
enum MemoFilter {
  /// 全部。
  all('全部'),

  /// 未完成。
  active('待办'),

  /// 已完成。
  done('已完成'),

  /// 有提醒的。
  reminder('有提醒');

  const MemoFilter(this.label);

  /// 显示名。
  final String label;
}

/// 当前筛选。
///
/// Riverpod 3.x 把 StateProvider 移到了 legacy.dart，
/// 这里用 NotifierProvider 替代。
class MemoFilterNotifier extends Notifier<MemoFilter> {
  @override
  MemoFilter build() => MemoFilter.all;

  /// 设置筛选。
  void set(MemoFilter filter) => state = filter;
}

final memoFilterProvider =
    NotifierProvider<MemoFilterNotifier, MemoFilter>(
  MemoFilterNotifier.new,
);

/// 按筛选条件过滤后的列表。
final filteredMemosProvider = Provider<AsyncValue<List<Memo>>>((ref) {
  final async = ref.watch(memoListProvider);
  final filter = ref.watch(memoFilterProvider);

  return async.whenData((list) {
    return switch (filter) {
      MemoFilter.all => list,
      MemoFilter.active => list.where((m) => !m.isDone).toList(),
      MemoFilter.done => list.where((m) => m.isDone).toList(),
      MemoFilter.reminder => list.where((m) => m.hasReminder).toList(),
    };
  });
});

/// 空的降级实现（未注入时使用）。
class _EmptyMemoRepository implements MemoRepository {
  const _EmptyMemoRepository();

  @override
  Stream<List<Memo>> watchAll() => Stream.value(const []);

  @override
  Future<Memo?> findById(int id) async => null;

  @override
  Future<int> create(Memo memo) async => 0;

  @override
  Future<void> update(Memo memo) async {}

  @override
  Future<void> delete(int id) async {}

  @override
  Future<void> toggleDone(int id) async {}

  @override
  Future<void> togglePinned(int id) async {}
}
