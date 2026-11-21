/// 日记仓储。
///
/// 普通日记与加密日记分开存储：
/// - 普通日记：`app_data.db` 的 `diary_entries` 表
/// - 加密日记：独立的 `encrypted_diary.db`，整库加密
///
/// 设计见 `docs/06-加密日记设计.md` §6。
///
/// ## 为什么加密库不随应用启动打开
///
/// 打开加密库需要密码。若在启动时打开，就必须让用户每次开应用都输密码，
/// 体验极差。因此改为「用户进入日记模块时才解锁」，
/// 且离开后自动上锁。
library;

import 'dart:async';
import 'dart:io';

import '../../domain/models/diary_entry.dart';
import '../database/encrypted_database.dart';

/// 日记仓储接口。
///
/// 分成 [RegularDiaryRepository] 与 [EncryptedDiaryRepository] 两部分，
/// 因为二者的打开时机、生命周期完全不同。
abstract interface class DiaryRepository {
  /// 监听全部日记，按日期倒序。
  Stream<List<DiaryEntry>> watchAll();

  /// 查询某天的日记。
  Future<List<DiaryEntry>> findByDate(DateTime date);

  /// 新建日记，返回 ID。
  Future<int> create(DiaryEntry entry);

  /// 更新日记。
  Future<void> update(DiaryEntry entry);

  /// 删除日记。
  Future<void> delete(int id);

  /// 按关键字搜索正文。
  Future<List<DiaryEntry>> search(String keyword);
}

/// 加密日记仓储接口。
///
/// 比普通仓储多出「解锁 / 上锁」的生命周期管理。
abstract interface class EncryptedDiaryRepository implements DiaryRepository {
  /// 是否已设置过密码。
  bool get hasPassword;

  /// 是否已解锁（密钥在内存中）。
  bool get isUnlocked;

  /// 首次设置密码并创建加密库。
  ///
  /// 调用前必须确认 [hasPassword] 为 false。
  Future<void> setupPassword(String password);

  /// 尝试用密码解锁。
  ///
  /// 密码错误时抛 [WrongPasswordException]。
  Future<void> unlock(String password);

  /// 上锁：关闭数据库并清除内存中的密钥。
  Future<void> lock();

  /// 修改密码。
  ///
  /// 需要重新加密整个数据库，因此耗时较长。
  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
  });
}

/// 密码错误。
class WrongPasswordException implements Exception {
  /// 创建异常。
  const WrongPasswordException();

  @override
  String toString() => '密码错误';
}

/// 加密日记未解锁。
class DiaryLockedException implements Exception {
  /// 创建异常。
  const DiaryLockedException();

  @override
  String toString() => '加密日记未解锁';
}
