/// 远程角色的持久化缓存。
///
/// ═══════════════════════════════════════════════════════════════
///  为什么需要
/// ═══════════════════════════════════════════════════════════════
///
/// 用户反馈：「每次打开都要一条条加载头像，很慢」。
///
/// 原因有两层：
/// 1. 详情缓存是 `static Map`——**只活在内存里**，
///    应用一重启就清空，下次搜索又得全部重新请求
/// 2. 搜索结果本身完全不缓存，同一关键词搜两次要请求两次
///
/// 每次搜索的耗时构成：
///   搜索请求       ~1.4s
///   补齐 12 条详情  12 × ~600ms ≈ 7s
///
/// 加了持久化缓存后，第二次搜同一个词几乎瞬间出结果。
///
/// ═══════════════════════════════════════════════════════════════
///  缓存策略
/// ═══════════════════════════════════════════════════════════════
///
/// · **有生日的记录**：长期有效（官方设定不会变）
/// · **没生日的记录**：也只缓存一段时间——
///   数据源可能后来补录，所以 30 天后重新请求
/// · 头像 URL 直接缓存，图片本身由 Image.network 自己的
///   磁盘缓存处理（Flutter 引擎默认会缓存网络图片）
library;

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

import '../database/app_database.dart';
import '../services/character_dataset.dart';

/// 缓存有效期：30 天。
const Duration kCharacterCacheTtl = Duration(days: 30);

/// 远程角色缓存仓储。
class CharacterCacheRepository {
  /// 创建仓储。
  CharacterCacheRepository(this._db);

  final AppDatabase _db;

  /// 批量读取缓存。
  ///
  /// 返回 `id → CharacterRecord` 的映射。
  /// 过期的条目会被跳过（当作未命中）。
  Future<Map<String, CharacterRecord>> getMany(List<String> ids) async {
    if (ids.isEmpty) return const {};

    try {
      final rows = await (_db.select(_db.characterCaches)
            ..where((t) => t.id.isIn(ids)))
          .get();

      final now = DateTime.now().millisecondsSinceEpoch;
      final ttlMs = kCharacterCacheTtl.inMilliseconds;
      final out = <String, CharacterRecord>{};

      for (final row in rows) {
        final age = now - row.fetchedAt;
        if (age > ttlMs) {
          // 过期，跳过。下次请求到新数据会覆盖。
          continue;
        }
        final record = _toRecord(row);
        if (record != null) out[row.id] = record;
      }

      return out;
    } catch (e) {
      debugPrint('读取角色缓存失败: $e');
      return const {};
    }
  }

  /// 写入一批缓存。
  Future<void> putMany(List<CharacterRecord> records) async {
    if (records.isEmpty) return;

    try {
      final now = DateTime.now().millisecondsSinceEpoch;

      await _db.batch((batch) {
        for (final r in records) {
          // month/day 为 0 表示「数据源没有生日」，
          // 存 null 更能表达这个语义
          final hasBirthday = r.month >= 1 && r.day >= 1;

          batch.insert(
            _db.characterCaches,
            CharacterCachesCompanion.insert(
              id: r.id,
              name: r.name,
              nameOriginal: Value(r.nameOriginal),
              month: Value(hasBirthday ? r.month : null),
              day: Value(hasBirthday ? r.day : null),
              avatarUrl: Value(r.avatar),
              source: r.source,
              sourceId: r.sourceId,
              fetchedAt: now,
            ),
            mode: InsertMode.insertOrReplace,
          );
        }
      });
    } catch (e) {
      debugPrint('写入角色缓存失败: $e');
    }
  }

  /// 清理过期缓存。
  Future<int> prune() async {
    try {
      final cutoff = DateTime.now()
          .subtract(kCharacterCacheTtl)
          .millisecondsSinceEpoch;

      return await (_db.delete(_db.characterCaches)
            ..where((t) => t.fetchedAt.isSmallerThanValue(cutoff)))
          .go();
    } catch (e) {
      debugPrint('清理角色缓存失败: $e');
      return 0;
    }
  }

  /// 缓存条目总数（用于设置页展示）。
  Future<int> count() async {
    try {
      final row = await _db
          .customSelect('SELECT COUNT(*) AS c FROM character_caches')
          .getSingle();
      return row.data['c'] as int? ?? 0;
    } catch (_) {
      return 0;
    }
  }

  CharacterRecord? _toRecord(CharacterCacheRow row) {
    try {
      return CharacterRecord(
        id: row.id,
        source: row.source,
        sourceId: row.sourceId,
        name: row.name,
        nameOriginal: row.nameOriginal,
        month: row.month ?? 0,
        day: row.day ?? 0,
        avatar: row.avatarUrl,
      );
    } catch (e) {
      debugPrint('缓存行转模型失败 ${row.id}: $e');
      return null;
    }
  }
}
