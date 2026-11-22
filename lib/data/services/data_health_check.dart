/// 数据自检与修复。
///
/// ═══════════════════════════════════════════════════════════════
///  为什么需要
/// ═══════════════════════════════════════════════════════════════
///
/// 曾经有一个数据污染路径：
///
///   在线搜索为提速，先用 `month: 0, day: 0` 占位返回结果，
///   用户点击时再补详情。但如果补详情失败（网络问题、
///   该角色在数据源里没有生日），0 就被当成真实生日
///   存进了数据库 —— 首页显示「0 月 0 日」。
///
/// 现在虽然加了构造断言和保存前校验，但**已经污染的历史数据
/// 仍然留在数据库里**。用户升级后依然看到那些坏记录。
///
/// 本模块在应用启动时扫描一次，把非法记录清理掉，
/// 并让用户知道发生了什么（而不是悄悄删数据）。
library;

import 'package:flutter/foundation.dart';

import '../../domain/models/person.dart';
import '../repositories/person_repository.dart';

/// 自检结果。
class DataCheckResult {
  /// 创建结果。
  const DataCheckResult({
    required this.removedCount,
    required this.removedNames,
  });

  /// 清理掉的记录数。
  final int removedCount;

  /// 被清理的记录名字（供提示）。
  final List<String> removedNames;

  /// 是否清理过。
  bool get hasCleanup => removedCount > 0;

  /// 空结果。
  static const none = DataCheckResult(removedCount: 0, removedNames: []);
}

/// 数据自检。
class DataHealthCheck {
  /// 创建自检。
  DataHealthCheck({required PersonRepository repository})
      : _repo = repository;

  final PersonRepository _repo;

  /// 扫描并清理非法生日记录。
  ///
  /// 只处理**确定非法**的记录（如 0 月 0 日、13 月 45 日）。
  /// 不碰任何合法数据。
  Future<DataCheckResult> cleanupInvalidBirthdays() async {
    try {
      final all = await _repo.watchAll().first;
      final invalid = <Person>[];

      for (final p in all) {
        if (!Person.isValidDate(p.birthMonth, p.birthDay)) {
          invalid.add(p);
        }
      }

      if (invalid.isEmpty) return DataCheckResult.none;

      final names = <String>[];
      for (final p in invalid) {
        debugPrint(
          '清理非法记录: ${p.displayName} '
          '(${p.birthMonth}/${p.birthDay})',
        );
        names.add(p.displayName);
        await _repo.delete(p.id);
      }

      return DataCheckResult(
        removedCount: invalid.length,
        removedNames: names,
      );
    } catch (e) {
      debugPrint('数据自检失败: $e');
      return DataCheckResult.none;
    }
  }
}
