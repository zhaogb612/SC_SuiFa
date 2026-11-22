/// 人物仓储。
///
/// 这是 UI 层访问人物数据的**唯一入口**。
/// 禁止在 `features/` 中直接使用 `AppDatabase`。
///
/// 当前为接口定义 + 骨架实现，具体查询逻辑在 P2 阶段补齐。
library;

import '../../domain/models/person.dart';
import '../../domain/models/reminder_rule.dart';

/// 人物仓储接口。
///
/// 抽象为接口是为了让 UI 层可依赖抽象、便于测试时替换为假实现。
abstract interface class PersonRepository {
  /// 监听所有人物，按「距下次生日天数」升序。
  ///
  /// 返回的 Stream 在数据变化时自动推送新值（drift 原生支持）。
  Stream<List<Person>> watchAll();

  /// 监听今日寿星。
  Stream<List<Person>> watchToday();

  /// 按 ID 查询单个人物。
  Future<Person?> findById(int id);

  /// 按关键字搜索本地人物。
  Future<List<Person>> search(String keyword);

  /// 新增人物，返回新记录的 ID。
  ///
  /// 实现需同时创建默认提醒规则
  /// （`ReminderConfig.defaultOffsetDays`）。
  Future<int> create(Person person);

  /// 更新人物。
  Future<void> update(Person person);

  /// 删除人物（级联删除其提醒规则）。
  Future<void> delete(int id);

  /// 切换收藏状态。
  Future<void> toggleFavorite(int id);

  /// 查询某人物的提醒规则。
  Future<List<ReminderRule>> rulesOf(int personId);

  /// 监听某人的提醒规则变化（响应式）。
  ///
  /// 与 [rulesOf] 的区别：这是 Stream，数据库一变就推送新值。
  /// UI 用它才能做到「改完提醒返回，列表立刻更新」，
  /// 而不是要杀掉应用重进。
  Stream<List<ReminderRule>> watchRules(int personId);

  /// 新增提醒规则。
  Future<int> addRule(ReminderRule rule);

  /// 更新提醒规则。
  Future<void> updateRule(ReminderRule rule);

  /// 删除提醒规则。
  Future<void> deleteRule(int id);
}
