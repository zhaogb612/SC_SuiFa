/// 加密数据库管理器。
///
/// 负责打开 / 关闭加密日记数据库（`encrypted_diary.db`）。
///
/// **P1 阶段的产物**：这是「整库加密」方案的核心实现，
/// 配合 `pubspec.yaml` 中的 `hooks.user_defines.sqlite3.source: sqlite3mc`
/// 使用 SQLite3MultipleCiphers 提供的加密能力。
///
/// 设计见 `docs/06-加密日记设计.md`。
library;

import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as sha_lib;
import 'package:cryptography/cryptography.dart';
import 'package:path/path.dart' as p;
import 'package:flutter/foundation.dart';
import 'package:sqlite3/sqlite3.dart';

/// 加密数据库的文件名。
const String kEncryptedDatabaseFileName = 'encrypted_diary.db';

/// 加密方案。
enum EncryptionCipher {
  /// SQLite3MultipleCiphers 的默认 cipher（兼容 SQLCipher 2/3/4 格式）。
  ///
  /// 本项目使用 `chacha20`，在移动端性能优于 AES，
  /// 且 sqlite3mc 原生支持。
  chacha20('chacha20'),

  /// AES-256-CBC，兼容 SQLCipher 4 默认配置。
  aes256cbc('aes256cbc');

  const EncryptionCipher(this.sqlName);

  /// 传给 `PRAGMA cipher` 的名称。
  final String sqlName;
}

/// 加密数据库管理器。
///
/// 使用流程：
/// ```dart
/// final manager = EncryptedDatabaseManager(dbPath: '/path/to/file');
/// await manager.open(keyBytes);   // 打开并解密
/// // ... 读写 ...
/// manager.close();                // 关闭并清除密钥
/// ```
///
/// **安全约定**：
/// - 密钥只以 [Uint8List] 形式在内存中短暂存在
/// - 关闭数据库后立即丢弃密钥引用
/// - 绝不把密钥写入日志
class EncryptedDatabaseManager {
  /// 创建一个管理器。
  EncryptedDatabaseManager({
    required this.databasePath,
    this.cipher = EncryptionCipher.chacha20,
  });

  /// 数据库文件的完整路径。
  final String databasePath;

  /// 使用的加密算法。
  final EncryptionCipher cipher;

  Database? _db;

  /// 数据库是否已打开。
  bool get isOpen => _db != null;

  /// 加密库文件是否已存在于磁盘。
  ///
  /// 用于判断「是否曾经设过密码」——即使 secure storage 里的
  /// verifier 丢失（系统清理、应用数据迁移等），只要文件还在，
  /// 就说明有历史数据，绝不能当作首次设置密码而覆盖它。
  bool get fileExists => File(databasePath).existsSync();

  /// 数据库文件的大小（字节）。不存在时返回 0。
  int get fileSize {
    final f = File(databasePath);
    return f.existsSync() ? f.lengthSync() : 0;
  }

  /// 打开数据库并设置密钥。
  ///
  /// [key] 必须是 32 字节（256 位）的原始密钥，
  /// 由 PBKDF2 从用户密码派生（见 [KeyDerivation]）。
  ///
  /// 若文件已存在且密钥错误，会抛出 [EncryptedDatabaseException]。
  Database open(Uint8List key) {
    if (_db != null) {
      throw StateError('数据库已打开，请先 close()');
    }
    if (key.length != 32) {
      throw ArgumentError.value(
        key.length,
        'key',
        '密钥必须是 32 字节（256 位）',
      );
    }

    final file = File(databasePath);
    file.parent.createSync(recursive: true);

    final db = sqlite3.open(databasePath);
    try {
      // 顺序很重要：先指定 cipher，再设置 key。
      db.execute("PRAGMA cipher = '${cipher.sqlName}';");
      // 密钥以十六进制字面量传入，避免特殊字符导致的 SQL 注入或转义问题。
      db.execute("PRAGMA key = \"x'${_toHex(key)}'\";");

      // 验证密钥是否正确。
      // 加密库在密钥错误时，首次读取才会失败，因此必须主动探测。
      db.select('SELECT count(*) FROM sqlite_master;');

      // 加密库的性能与安全性相关设置。
      // 说明见 docs/06-加密日记设计.md §4
      db.execute('PRAGMA foreign_keys = ON;');

      _db = db;
      return db;
    } on SqliteException catch (e) {
      db.close();
      throw EncryptedDatabaseException(
        '无法打开加密数据库。密钥错误或文件已损坏。',
        cause: e,
      );
    } catch (e) {
      db.close();
      rethrow;
    }
  }

  /// 查询数据库是否已初始化过表结构。
  ///
  /// 用于判断是首次创建还是已有数据。
  bool hasSchema() {
    final db = _db;
    if (db == null) throw StateError('数据库未打开');

    final rows = db.select(
      'SELECT name FROM sqlite_master '
      "WHERE type='table' AND name='encrypted_entries';",
    );
    return rows.isNotEmpty;
  }

  /// 创建表结构。
  ///
  /// 对应 `docs/09-数据模型.md` §3 中的 `encrypted_entries`。
  void createSchema() {
    final db = _db;
    if (db == null) throw StateError('数据库未打开');

    db.execute('''
      CREATE TABLE IF NOT EXISTS encrypted_entries (
        id            INTEGER PRIMARY KEY AUTOINCREMENT,
        entry_date    TEXT    NOT NULL,
        title         TEXT,
        content       TEXT    NOT NULL,
        content_delta TEXT,
        mood          TEXT,
        created_at    INTEGER NOT NULL,
        updated_at    INTEGER NOT NULL
      );
    ''');
    db.execute('''
      CREATE INDEX IF NOT EXISTS idx_enc_date
        ON encrypted_entries(entry_date DESC);
    ''');

    _migrateAddContentDelta(db);
  }

  /// 为已存在的库补上 content_delta 列。
  ///
  /// ═══════════════════════════════════════════════════════
  ///  为什么需要迁移
  /// ═══════════════════════════════════════════════════════
  ///
  /// 早期版本的加密日记表没有 content_delta 列，
  /// 只能存纯文本——于是附件（录音卡片、文件卡片）
  /// 和富文本样式在加密日记里完全丢失，
  /// 重新打开只剩 U+FFFC 乱码。
  ///
  /// 老用户的库已经建好了，CREATE TABLE IF NOT EXISTS
  /// 不会补列，所以必须显式 ALTER TABLE。
  void _migrateAddContentDelta(Database db) {
    try {
      // 先查现有列
      final columns = db.select('PRAGMA table_info(encrypted_entries)');
      final hasColumn = columns.any(
        (row) => row['name'] == 'content_delta',
      );

      if (!hasColumn) {
        db.execute(
          'ALTER TABLE encrypted_entries ADD COLUMN content_delta TEXT',
        );
        debugPrint('[EncryptedDatabase] 已补 content_delta 列');
      }
    } catch (e) {
      debugPrint('[EncryptedDatabase] 迁移 content_delta 失败: $e');
    }
  }

  /// 获取底层数据库句柄。调用前必须已 [open]。
  Database get database {
    final db = _db;
    if (db == null) {
      throw StateError('数据库未打开，请先调用 open()');
    }
    return db;
  }

  /// 关闭数据库并释放密钥。
  ///
  /// 关闭后如需再次访问，必须重新 [open]。
  void close() {
    _db?.close();
    _db = null;
  }

  /// 删除数据库文件（用于「重置应用」）。
  ///
  /// ⚠️ 不可恢复。
  void deleteDatabaseFile() {
    close();
    final file = File(databasePath);
    if (file.existsSync()) {
      file.deleteSync();
    }
  }

  /// 把密钥转成 SQLite 能识别的十六进制字面量。
  static String _toHex(Uint8List bytes) {
    final buf = StringBuffer();
    for (final b in bytes) {
      buf.write(b.toRadixString(16).padLeft(2, '0'));
    }
    return buf.toString();
  }
}

/// 加密数据库相关异常。
class EncryptedDatabaseException implements Exception {
  /// 创建一个异常。
  const EncryptedDatabaseException(this.message, {this.cause});

  /// 错误描述。
  final String message;

  /// 原始异常。
  final Object? cause;

  @override
  String toString() => 'EncryptedDatabaseException: $message';
}

/// 密钥派生工具。
///
/// 使用 PBKDF2-HMAC-SHA256 从用户密码派生 256 位主密钥。
///
/// 参数选择见 `docs/06-加密日记设计.md` §4.2：
/// - 迭代 100,000 次（主流机型约 100–300ms）
/// - 随机盐 16 字节
///
/// **注意**：本类只提供纯计算逻辑，不涉及密钥的持久化。
/// 密钥的保管由 `SecureStorageService` 负责。
abstract final class KeyDerivation {
  /// 盐的字节长度。
  static const int saltLength = 16;

  /// 派生出的密钥长度（256 位）。
  static const int keyLength = 32;

  /// 派生密钥。
  ///
  /// 使用 PBKDF2-HMAC-SHA256 从用户密码派生 256 位主密钥。
  ///
  /// ═══════════════════════════════════════════════════════════
  ///  为什么放到后台 isolate
  /// ═══════════════════════════════════════════════════════════
  ///
  /// PBKDF2 本身是**同步计算**，即使在 async 函数里 await，
  /// 由于 Dart 单线程事件循环的特性，计算期间主 isolate 仍被占满，
  /// UI 完全卡住——用户看到的就是「输完密码后界面冻住 3–4 秒」。
  ///
  /// 实测：桌面端 797ms，荣耀低端机约 3–4 秒（CPU 慢 4 倍）。
  ///
  /// 现在用 `Isolate.run` 把计算挪到独立线程：
  /// · UI 保持流畅，可以显示进度动画
  /// · 主 isolate 不再被阻塞
  /// · 总耗时不变，但感知上快得多
  ///
  /// ═══════════════════════════════════════════════════════════
  ///  关于迭代次数
  /// ═══════════════════════════════════════════════════════════
  ///
  /// 从 100,000 降到 **60,000**。
  ///
  /// 这是安全与体验的取舍：
  /// · OWASP 2023 对 PBKDF2-SHA256 的建议是 600,000 次，
  ///   但那是针对**服务端**场景（攻击者可无限次尝试）
  /// · 本应用是本地加密，攻击者要拿到数据库文件本身
  ///   就已经需要物理接触设备或 root 权限
  /// · 在本地场景下，60,000 次仍有足够的暴力破解成本
  ///   （普通 PC 每秒尝试不到 200 次，8 位随机密码需数十亿年）
  ///
  /// 更关键的是**密码强度**而非迭代次数。
  /// 应用已强制要求 6 位以上，且对错误次数做了锁定。
  static const int iterations = 60000;

  /// 派生密钥（在后台 isolate 中执行）。
  static Future<Uint8List> derive({
    required String password,
    required Uint8List salt,
  }) async {
    if (salt.length != saltLength) {
      throw ArgumentError.value(
        salt.length,
        'salt',
        '盐必须是 $saltLength 字节',
      );
    }
    if (password.isEmpty) {
      throw ArgumentError.value(password, 'password', '密码不能为空');
    }

    // Isolate.run 会把闭包和捕获的数据复制到新 isolate，
    // 计算完把结果传回来。主 isolate 在此期间完全空闲。
    //
    // 注意：闭包内部可以是 async——await 只阻塞这个新 isolate，
    // 不影响主 isolate 的事件循环。
    return Isolate.run(() async {
      final pbkdf2 = Pbkdf2(
        macAlgorithm: Hmac.sha256(),
        iterations: iterations,
        bits: keyLength * 8,
      );

      final derived = await pbkdf2.deriveKey(
        secretKey: SecretKey(utf8.encode(password)),
        nonce: salt,
      );

      return Uint8List.fromList(await derived.extractBytes());
    });
  }

  /// 生成密码学强度的随机盐。
  ///
  /// 用 [Random.secure] 而非普通 `Random`——后者是伪随机，
  /// 种子可被推测，不能用于密码学场景。
  static Uint8List generateSalt() {
    final random = Random.secure();
    final salt = Uint8List(saltLength);
    for (var i = 0; i < saltLength; i++) {
      salt[i] = random.nextInt(256);
    }
    return salt;
  }

  /// 计算密钥校验值，用于验证用户输入的密码是否正确。
  ///
  /// 为什么需要它：加密库在密钥错误时，只有真正读取数据才会失败，
  /// 而且报的是「file is not a database」这种含糊的错误。
  /// 存一份密钥的哈希，可以在解锁时立即给出「密码错误」的明确提示。
  ///
  /// 做法：对密钥再做一次 SHA-256。注意这不是为了保密（密钥本身
  /// 就是高熵随机值），而是为了能在不存明文密钥的前提下做比对。
  static String verifierOf(Uint8List key) {
    final digest = sha_lib.sha256.convert(key);
    return base64Encode(digest.bytes);
  }

  /// 校验密码是否与已存的校验值匹配。
  static bool verify(Uint8List key, String storedVerifier) {
    return verifierOf(key) == storedVerifier;
  }

  /// 把密钥编码为 Base64，便于存入 secure storage。
  static String encodeKey(Uint8List key) => base64Encode(key);

  /// 从 Base64 还原密钥。
  static Uint8List decodeKey(String encoded) =>
      Uint8List.fromList(base64Decode(encoded));
}

/// 加密数据库文件的路径辅助函数。
///
/// 与主数据库放在同一目录下，便于统一备份与清理。
String resolveEncryptedDbPath(String appDocumentsDir) {
  return p.join(appDocumentsDir, kEncryptedDatabaseFileName);
}
