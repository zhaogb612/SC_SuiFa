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
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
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
      db.dispose();
      throw EncryptedDatabaseException(
        '无法打开加密数据库。密钥错误或文件已损坏。',
        cause: e,
      );
    } catch (e) {
      db.dispose();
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
      "SELECT name FROM sqlite_master "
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
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        entry_date  TEXT    NOT NULL,
        title       TEXT,
        content     TEXT    NOT NULL,
        mood        TEXT,
        created_at  INTEGER NOT NULL,
        updated_at  INTEGER NOT NULL
      );
    ''');
    db.execute('''
      CREATE INDEX IF NOT EXISTS idx_enc_date
        ON encrypted_entries(entry_date DESC);
    ''');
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
    _db?.dispose();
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
  /// PBKDF2 迭代次数。
  ///
  /// 降低此值会削弱暴力破解成本，**不要随意下调**。
  /// 若低端机实测超过 1 秒，可下调至 50_000，
  /// 但必须同步记录到数据集版本号以便将来升级。
  static const int iterations = 100000;

  /// 盐的字节长度。
  static const int saltLength = 16;

  /// 派生出的密钥长度（256 位）。
  static const int keyLength = 32;

  /// 派生密钥。
  ///
  /// ⚠️ **当前为占位实现，尚未使用真实的 PBKDF2**。
  ///
  /// TODO(P5): 改用 `package:cryptography` 的 Pbkdf2：
  /// ```dart
  /// final pbkdf2 = Pbkdf2(
  ///   macAlgorithm: Hmac.sha256(),
  ///   iterations: iterations,
  ///   bits: keyLength * 8,
  /// );
  /// final key = await pbkdf2.deriveKey(
  ///   secretKey: SecretKey(utf8.encode(password)),
  ///   nonce: salt,
  /// );
  /// ```
  ///
  /// 在实现之前，本方法会抛出异常，避免误用不安全的占位逻辑。
  static Uint8List derive({
    required String password,
    required Uint8List salt,
  }) {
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
    throw UnimplementedError(
      'KeyDerivation.derive 将在 P5 阶段基于 package:cryptography 实现。'
      '当前故意抛出异常，以避免使用不安全的占位逻辑。',
    );
  }

  /// 生成随机盐。
  ///
  /// TODO(P5): 改用 `Random.secure()` 或 `package:cryptography` 的
  /// SecureRandom，确保密码学强度。
  static Uint8List generateSalt() {
    throw UnimplementedError(
      'KeyDerivation.generateSalt 将在 P5 阶段实现。',
    );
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
