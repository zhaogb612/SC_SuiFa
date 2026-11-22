/// 备忘录仓储。
library;

import '../../domain/models/memo.dart';

/// 备忘录仓储接口。
abstract interface class MemoRepository {
  /// 监听全部备忘录（置顶优先、未完成优先、按时间倒序）。
  Stream<List<Memo>> watchAll();

  /// 查询单条。
  Future<Memo?> findById(int id);

  /// 创建，返回新 id。
  Future<int> create(Memo memo);

  /// 更新。
  Future<void> update(Memo memo);

  /// 删除。
  Future<void> delete(int id);

  /// 切换完成状态。
  Future<void> toggleDone(int id);

  /// 切换置顶状态。
  Future<void> togglePinned(int id);
}
