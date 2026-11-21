/// P1 · 加密数据库 Spike 验证脚本。
///
/// **这是项目最高优先级的验证工具。**
///
/// 目的：验证「sqlite3 + SQLite3MultipleCiphers 整库加密」方案
/// 在真实环境中是否可用。若此方案不可行，必须切换到方案 B
/// （字段级 AES 加密），这会改变数据库设计，因此**必须在早期验证**。
///
/// 运行方式（在有 Flutter/Dart 的机器上）：
/// ```
/// dart run scripts/verify_encryption.dart
/// ```
///
/// 前置条件：
///   pubspec.yaml 中已配置
///   hooks.user_defines.sqlite3.source: sqlite3mc
///
/// 检查项对应 `docs/06-加密日记设计.md` §10 的 Spike 任务清单。
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';

/// 验证结果。
class _Check {
  _Check(this.name, this.passed, [this.detail = '']);
  final String name;
  final bool passed;
  final String detail;
}

Future<void> main() async {
  stdout.writeln('=== P1 加密数据库 Spike 验证 ===');
  stdout.writeln('时间: ${DateTime.now().toIso8601String()}');
  stdout.writeln('');

  final checks = <_Check>[];
  final tmpDir = Directory.systemTemp.createTempSync('bb_enc_verify_');
  final dbPath = '${tmpDir.path}/encrypted_diary.db';
  final plainPath = '${tmpDir.path}/plain.db';

  try {
    // ── 检查 1：加密能力是否可用 ────────────────────────────
    checks.add(_checkCipherAvailable());

    // ── 检查 2：写入加密库 ──────────────────────────────────
    final written = _writeEncrypted(dbPath);
    checks.add(written);

    // ── 检查 3：文件是否真的是密文 ──────────────────────────
    checks.add(_checkFileIsCiphertext(dbPath));

    // ── 检查 4：错误密钥无法打开 ────────────────────────────
    checks.add(_checkWrongKeyRejected(dbPath));

    // ── 检查 5：正确密钥可以读回数据 ────────────────────────
    checks.add(_checkCorrectKeyReads(dbPath));

    // ── 检查 6：文件头不是 SQLite 魔数 ──────────────────────
    checks.add(_checkNoSqliteMagic(dbPath));

    // ── 检查 7：对比未加密库的文件头 ────────────────────────
    checks.add(_checkPlainForComparison(plainPath));
  } finally {
    // 清理临时文件
    try {
      tmpDir.deleteSync(recursive: true);
    } catch (_) {
      // 忽略清理失败
    }
  }

  // ── 输出报告 ──────────────────────────────────────────────
  stdout.writeln('');
  stdout.writeln('── 结果 ──');
  var failures = 0;
  for (final c in checks) {
    final mark = c.passed ? 'PASS' : 'FAIL';
    stdout.writeln('[$mark] ${c.name}');
    if (c.detail.isNotEmpty) {
      stdout.writeln('       ${c.detail}');
    }
    if (!c.passed) failures++;
  }

  stdout.writeln('');
  if (failures == 0) {
    stdout.writeln('✅ 全部通过。可以继续采用方案 A（整库加密）。');
    stdout.writeln('');
    stdout.writeln('下一步：把本结论记录到 docs/06-加密日记设计.md §10');
  } else {
    stdout.writeln('❌ $failures 项失败。');
    stdout.writeln('');
    stdout.writeln('请评估是否需要回退到方案 B（字段级 AES 加密）。');
    stdout.writeln('步骤见 docs/06-加密日记设计.md §2.2 与 §3.4');
  }

  exitCode = failures == 0 ? 0 : 1;
}

// ─────────────────────────────────────────────────────────────

/// 检查当前 sqlite3 构建是否支持加密。
///
/// **检测方式说明（实测修正）**：
/// SQLite3MultipleCiphers 并**不**提供 `PRAGMA cipher_version`
/// （那是 SQLCipher 的接口）。实测 `PRAGMA cipher_version` 返回空，
/// 但 `PRAGMA cipher` 会返回当前 cipher 名称（如 `chacha20`）。
///
/// 因此正确的检测顺序是：
///   1. 先尝试 `PRAGMA cipher`（sqlite3mc）
///   2. 回退到 `PRAGMA cipher_version`（SQLCipher）
///
/// 若两者都为空，说明使用的是未加密的上游 SQLite。
_Check _checkCipherAvailable() {
  try {
    final db = sqlite3.openInMemory();
    try {
      // 1) SQLite3MultipleCiphers：PRAGMA cipher 返回当前 cipher 名
      try {
        final rows = db.select('PRAGMA cipher;');
        if (rows.isNotEmpty && rows.first.values.isNotEmpty) {
          final v = rows.first.values.first?.toString() ?? '';
          if (v.isNotEmpty) {
            return _Check(
              '加密能力可用',
              true,
              '检测到 SQLite3MultipleCiphers，当前 cipher = $v'
                  '（SQLite ${sqlite3.version.libVersion}）',
            );
          }
        }
      } catch (_) {
        // 忽略，继续尝试下一种检测方式
      }

      // 2) SQLCipher：PRAGMA cipher_version 返回版本串
      try {
        final rows = db.select('PRAGMA cipher_version;');
        if (rows.isNotEmpty && rows.first.values.isNotEmpty) {
          final v = rows.first.values.first?.toString() ?? '';
          if (v.isNotEmpty) {
            return _Check(
              '加密能力可用',
              true,
              '检测到 SQLCipher，cipher_version = $v',
            );
          }
        }
      } catch (_) {
        // 忽略
      }

      return _Check(
        '加密能力可用',
        false,
        'PRAGMA cipher 与 cipher_version 均无返回，'
            '说明使用的是未加密的上游 SQLite。\n'
            '       请确认 pubspec.yaml 中 '
            'hooks.user_defines.sqlite3.source = sqlite3mc，'
            '并重新执行 flutter pub get 与构建。',
      );
    } finally {
      db.close();
    }
  } catch (e) {
    return _Check('加密能力可用', false, '查询失败: $e');
  }
}

/// 写入一个加密数据库。
_Check _writeEncrypted(String path) {
  try {
    final db = sqlite3.open(path);
    try {
      db.execute('PRAGMA cipher = "chacha20";');
      db.execute('PRAGMA key = "correct-horse-battery-staple";');

      db.execute('''
        CREATE TABLE IF NOT EXISTS entries (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          content TEXT NOT NULL
        );
      ''');
      db.execute(
        'INSERT INTO entries (content) VALUES (?)',
        ['这是只有用正确密钥才能读到的内容'],
      );

      // 强制把 WAL/缓存刷入主文件，确保后续检查读到的是最终文件
      db.execute('PRAGMA wal_checkpoint(TRUNCATE);');

      return _Check('写入加密库', true, path);
    } finally {
      db.close();
    }
  } catch (e) {
    return _Check('写入加密库', false, '$e');
  }
}

/// 检查文件内容不是明文。
_Check _checkFileIsCiphertext(String path) {
  try {
    final file = File(path);
    if (!file.existsSync()) {
      return _Check('文件已生成', false, '文件不存在: $path');
    }

    final bytes = file.readAsBytesSync();
    if (bytes.length < 100) {
      return _Check('文件已生成', false, '文件过小: ${bytes.length} 字节');
    }

    // 尝试在文件中搜索明文标记
    final text = latin1.decode(bytes, allowInvalid: true);
    final hasPlaintext = text.contains('只有用正确密钥') ||
        text.contains('CREATE TABLE entries');

    return _Check(
      '文件内容已加密',
      !hasPlaintext,
      hasPlaintext
          ? '⚠️ 在文件中找到了明文片段，加密未生效！'
          : '文件中未找到明文片段（${bytes.length} 字节）',
    );
  } catch (e) {
    return _Check('文件内容已加密', false, '$e');
  }
}

/// 检查错误的密钥无法打开数据库。
_Check _checkWrongKeyRejected(String path) {
  try {
    final db = sqlite3.open(path);
    try {
      db.execute('PRAGMA cipher = "chacha20";');
      db.execute('PRAGMA key = "this-is-a-wrong-key";');

      // 错误密钥时，读取会失败
      db.select('SELECT count(*) FROM sqlite_master;');

      // 如果没有抛异常，说明密钥校验没生效 —— 这是严重问题
      return _Check(
        '错误密钥被拒绝',
        false,
        '⚠️ 使用错误密钥竟然读到了数据！加密未真正生效。',
      );
    } finally {
      db.close();
    }
  } on SqliteException catch (e) {
    return _Check(
      '错误密钥被拒绝',
      true,
      '正确抛出异常: ${e.message}',
    );
  } catch (e) {
    // 其他异常也算拒绝
    return _Check('错误密钥被拒绝', true, '抛出异常: $e');
  }
}

/// 检查正确密钥能读回数据。
_Check _checkCorrectKeyReads(String path) {
  try {
    final db = sqlite3.open(path);
    try {
      db.execute('PRAGMA cipher = "chacha20";');
      db.execute('PRAGMA key = "correct-horse-battery-staple";');

      final rows = db.select('SELECT content FROM entries;');
      if (rows.isEmpty) {
        return _Check('正确密钥可读回数据', false, '未读到任何行');
      }

      final content = rows.first['content']?.toString() ?? '';
      final ok = content.contains('只有用正确密钥');

      return _Check(
        '正确密钥可读回数据',
        ok,
        ok ? '内容完整还原' : '内容不匹配: $content',
      );
    } finally {
      db.close();
    }
  } catch (e) {
    return _Check('正确密钥可读回数据', false, '$e');
  }
}

/// 检查文件头不是 SQLite 的魔数。
///
/// 未加密的 SQLite 文件以 "SQLite format 3\0" 开头（16 字节）。
/// 加密后此魔数不复存在。
_Check _checkNoSqliteMagic(String path) {
  try {
    final bytes = File(path).readAsBytesSync();
    final header = latin1.decode(
      bytes.sublist(0, bytes.length < 16 ? bytes.length : 16),
      allowInvalid: true,
    );
    final hasMagic = header.startsWith('SQLite format 3');

    return _Check(
      '文件头不含 SQLite 魔数',
      !hasMagic,
      hasMagic
          ? '⚠️ 文件头仍为 "SQLite format 3"，加密可能未生效。'
          : '文件头已变（非标准 SQLite 格式）',
    );
  } catch (e) {
    return _Check('文件头不含 SQLite 魔数', false, '$e');
  }
}

/// 生成一个未加密的库作为对照，验证检查逻辑本身有效。
///
/// 如果这个对照库也被判定为"已加密"，说明检查方法有问题。
_Check _checkPlainForComparison(String path) {
  try {
    final db = sqlite3.open(path);
    try {
      db.execute('CREATE TABLE t (x TEXT);');
      db.execute("INSERT INTO t VALUES ('plain marker');");
    } finally {
      db.close();
    }

    final bytes = File(path).readAsBytesSync();
    final header = latin1.decode(
      bytes.sublist(0, bytes.length < 16 ? bytes.length : 16),
      allowInvalid: true,
    );
    final hasMagic = header.startsWith('SQLite format 3');

    return _Check(
      '对照组（未加密）确实是明文',
      hasMagic,
      hasMagic
          ? '对照组检测正常，说明前面的加密判定可信'
          : '⚠️ 对照组也未检测到魔数，检查逻辑可能有误',
    );
  } catch (e) {
    return _Check('对照组（未加密）确实是明文', false, '$e');
  }
}

/// 供应用代码复用的密钥十六进制转换。
// ignore: unused_element
String _toHex(Uint8List bytes) {
  final buf = StringBuffer();
  for (final b in bytes) {
    buf.write(b.toRadixString(16).padLeft(2, '0'));
  }
  return buf.toString();
}
