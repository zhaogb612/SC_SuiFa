/// 加密压缩备份。
///
/// ═══════════════════════════════════════════════════════════════
///  为什么不用普通 JSON
/// ═══════════════════════════════════════════════════════════════
///
/// 旧方案导出的是明文 JSON，问题：
/// · **头像不在里面**——换手机后头像全丢
/// · 任何人拿到文件都能直接读到所有生日、备注、日记
/// · 明文 JSON 容易被随意编辑，导入时无法验证完整性
///
/// ═══════════════════════════════════════════════════════════════
///  新格式
/// ═══════════════════════════════════════════════════════════════
///
/// 文件扩展名 `.sjb`（SuiJian Backup），结构：
///
///     [16 字节 salt][12 字节 nonce][密文...]
///
/// · 明文内容是一个 **ZIP 压缩包**，包含：
///   - `data.json`    人物、提醒规则、日记
///   - `avatars/*`    所有本地头像图片
/// · 用 AES-256-GCM 加密（带完整性校验，篡改会被发现）
/// · 密钥由用户密码经 PBKDF2-HMAC-SHA256（20 万次）派生
///
/// 为什么加密后再压缩→ 不，是**先压缩再加密**：
/// 压缩需要重复模式，加密后的数据没有模式，压不动。
///
/// ═══════════════════════════════════════════════════════════════
///  安全说明
/// ═══════════════════════════════════════════════════════════════
///
/// · 密码不保存在任何地方，忘记即无法恢复
/// · 每次导出使用新的随机 salt 与 nonce
/// · GCM 的认证标签确保文件未被篡改
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:cryptography/cryptography.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../domain/models/diary_entry.dart';
import '../../domain/models/person.dart';
import '../../domain/models/reminder_rule.dart';
import '../repositories/diary_repository.dart';
import '../repositories/person_repository.dart';

/// 备份格式版本。
const int kBackupFormatVersion = 2;

/// 备份文件扩展名。
const String kBackupExtension = 'sjb';

/// 备份魔法头（用于识别文件类型）。
const String kBackupMagic = 'SUIJIAN2';

/// PBKDF2 迭代次数。
///
/// 备份只在导出/导入时计算一次，不影响日常使用，
/// 所以可以用比日记解锁更高的迭代次数（20 万）。
const int kBackupPbkdf2Iterations = 200000;

/// 导出结果。
class BackupResult {
  /// 创建结果。
  const BackupResult({
    required this.fileUri,
    required this.personCount,
    required this.diaryCount,
    required this.avatarCount,
    required this.byteSize,
  });

  /// 保存位置（SAF 返回的 URI 或路径）。
  final String fileUri;

  /// 人物数。
  final int personCount;

  /// 日记数。
  final int diaryCount;

  /// 头像数。
  final int avatarCount;

  /// 文件大小（字节）。
  final int byteSize;
}

/// 导入结果。
class RestoreResult {
  /// 创建结果。
  const RestoreResult({
    required this.personCount,
    required this.diaryCount,
    required this.avatarCount,
    this.warning,
  });

  /// 导入的人物数。
  final int personCount;

  /// 导入的日记数。
  final int diaryCount;

  /// 恢复的头像数。
  final int avatarCount;

  /// 警告信息。
  final String? warning;
}

/// 备份过程中的错误。
class BackupException implements Exception {
  /// 创建异常。
  const BackupException(this.message);

  /// 错误描述。
  final String message;

  @override
  String toString() => message;
}

/// 加密备份服务。
class BackupService {
  /// 创建服务。
  BackupService({
    required PersonRepository personRepository,
    required DiaryRepository diaryRepository,
  })  : _personRepo = personRepository,
        _diaryRepo = diaryRepository;

  final PersonRepository _personRepo;
  final DiaryRepository _diaryRepo;

  /// AES-GCM 算法。
  final _algorithm = AesGcm.with256bits();

  /// PBKDF2 算法。
  final _kdf = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: kBackupPbkdf2Iterations,
    bits: 256,
  );

  // ═══════════════════════════════════════════════════════════
  //  导出
  // ═══════════════════════════════════════════════════════════

  /// 导出为加密压缩包。
  ///
  /// [password] 由用户设置，至少 6 位。
  /// 返回 null 表示用户取消了保存对话框。
  Future<BackupResult?> exportEncrypted({
    required String password,
  }) async {
    if (password.length < 6) {
      throw const BackupException('备份密码至少 6 位');
    }

    // 1. 收集数据
    final persons = await _personRepo.watchAll().first;
    final diaries = await _diaryRepo.watchAll().first;

    final rulesByPerson = <int, List<ReminderRule>>{};
    for (final p in persons) {
      final rules = await _personRepo.rulesOf(p.id);
      if (rules.isNotEmpty) rulesByPerson[p.id] = rules;
    }

    // 2. 收集头像文件
    final avatars = <String, Uint8List>{};
    for (final p in persons) {
      final path = p.avatarPath;
      if (path == null || path.isEmpty) continue;

      final file = File(path);
      if (!await file.exists()) continue;

      try {
        avatars[_attachmentKey(path)] = await file.readAsBytes();
      } catch (e) {
        debugPrint('读取头像失败 $path: $e');
      }
    }

    // 3. 收集日记附件（图片、录音、文件）
    //
    // 日记正文里以 Quill 的 image embed 引用本地 WebP 路径。
    // 这些文件必须一起打包，否则换手机后图片全丢。
    //
    // 收哪些：
    // · 正文里引用的 WebP 图片
    // · 录音附件（正文里以「🎙 录音附件 xxx.m4a」形式引用）
    final diaryImages = <String, Uint8List>{};
    final recordings = <String, Uint8List>{};

    for (final d in diaries) {
      // 从 Delta 里抽 image embed
      final deltaRaw = d.contentDelta;
      final imagePaths = <String>{};

      if (deltaRaw != null && deltaRaw.isNotEmpty) {
        try {
          final delta = jsonDecode(deltaRaw) as List;
          for (final op in delta) {
            if (op is! Map) continue;
            final insert = op['insert'];
            if (insert is Map && insert.containsKey('image')) {
              final v = insert['image'];
              if (v is String && v.isNotEmpty) imagePaths.add(v);
            }
          }
        } catch (e) {
          debugPrint('解析日记 Delta 失败: $e');
        }
      }

      for (final path in imagePaths) {
        final file = File(path);
        if (!await file.exists()) continue;
        try {
          diaryImages[_attachmentKey(path)] = await file.readAsBytes();
        } catch (e) {
          debugPrint('读取日记图片失败 $path: $e');
        }
      }

      // 从纯文本里抽录音文件名
      final recPattern = RegExp(r'🎙 录音附件 (\S+?\.m4a)');
      for (final m in recPattern.allMatches(d.content)) {
        final name = m.group(1);
        if (name == null || name.isEmpty) continue;

        // 录音都放在固定目录，按文件名拼路径
        final path = await _findRecording(name);
        if (path == null) continue;

        try {
          recordings[name] = await File(path).readAsBytes();
        } catch (e) {
          debugPrint('读取录音失败 $path: $e');
        }
      }
    }

    // 4. 组装 JSON
    final now = DateTime.now();
    final payload = {
      'magic': kBackupMagic,
      'formatVersion': kBackupFormatVersion,
      'app': 'sui-jian',
      'exportedAt': now.toUtc().toIso8601String(),
      'counts': {
        'persons': persons.length,
        'diaries': diaries.length,
        'avatars': avatars.length,
        'images': diaryImages.length,
        'recordings': recordings.length,
      },
      'persons': persons.map(_personToJson).toList(),
      'reminderRules': {
        for (final e in rulesByPerson.entries)
          e.key.toString(): e.value.map(_ruleToJson).toList(),
      },
      'diaries': diaries.map(_diaryToJson).toList(),
    };

    // 5. 打包成 ZIP
    final archive = Archive();

    final jsonBytes = utf8.encode(
      const JsonEncoder.withIndent(' ').convert(payload),
    );
    archive.addFile(
      ArchiveFile('data.json', jsonBytes.length, jsonBytes),
    );

    void addFiles(String prefix, Map<String, Uint8List> files) {
      for (final entry in files.entries) {
        archive.addFile(
          ArchiveFile(
            '$prefix/${entry.key}',
            entry.value.length,
            entry.value,
          ),
        );
      }
    }

    addFiles('avatars', avatars);
    addFiles('diary_images', diaryImages);
    addFiles('recordings', recordings);


    final zipBytes = ZipEncoder().encode(archive);
    if (zipBytes.isEmpty) {
      throw const BackupException('压缩失败');
    }

    // 5. 加密
    final encrypted = await _encrypt(
      Uint8List.fromList(zipBytes),
      password,
    );

    // 6. 让用户选保存位置
    final stamp = _timestamp(now);
    final uri = await FilePicker.saveFile(
      dialogTitle: '保存加密备份',
      fileName: 'sui-jian-$stamp.$kBackupExtension',
      bytes: encrypted,
      mimeType: 'application/octet-stream',
    );

    if (uri == null) return null;

    return BackupResult(
      fileUri: uri.toString(),
      personCount: persons.length,
      diaryCount: diaries.length,
      avatarCount: avatars.length,
      byteSize: encrypted.length,
    );
  }

  /// 加密：salt(16) + nonce(12) + ciphertext + mac(16)。
  Future<Uint8List> _encrypt(Uint8List plain, String password) async {
    // salt 用于派生密钥，每次导出都不同
    final salt = _randomBytes(16);
    final key = await _deriveKey(password, salt);

    final secretBox = await _algorithm.encrypt(
      plain,
      secretKey: key,
    );

    final builder = BytesBuilder();
    builder.add(salt);
    builder.add(secretBox.nonce);
    builder.add(secretBox.cipherText);
    builder.add(secretBox.mac.bytes);

    return builder.toBytes();
  }

  // ═══════════════════════════════════════════════════════════
  //  导入
  // ═══════════════════════════════════════════════════════════

  /// 从加密备份恢复。
  ///
  /// [bytes] 是完整文件内容。
  /// 密码错误会抛 [BackupException]。
  Future<RestoreResult> restoreEncrypted({
    required Uint8List bytes,
    required String password,
  }) async {
    if (bytes.length < 16 + 12 + 16) {
      throw const BackupException('文件太小，不是有效的备份');
    }

    // 1. 解密
    final zipBytes = await _decrypt(bytes, password);

    // 2. 解压
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(zipBytes);
    } catch (e) {
      throw const BackupException('压缩包损坏，无法解压');
    }

    // 3. 读 data.json
    final dataFile = archive.files.firstWhere(
      (f) => f.name == 'data.json',
      orElse: () => ArchiveFile('', 0, <int>[]),
    );
    if (dataFile.name.isEmpty) {
      throw const BackupException('备份缺少数据文件');
    }

    final Map<String, dynamic> json;
    try {
      json =
          jsonDecode(utf8.decode(dataFile.content as List<int>))
              as Map<String, dynamic>;
    } catch (e) {
      throw const BackupException('数据文件格式错误');
    }

    // 4. 校验版本
    if (json['magic'] != kBackupMagic) {
      throw const BackupException('这不是岁笺的备份文件');
    }
    final version = json['formatVersion'] as int?;
    if (version == null) {
      throw const BackupException('缺少格式版本');
    }
    if (version > kBackupFormatVersion) {
      throw const BackupException('备份来自更新版本的应用，请先升级');
    }

    // 5. 还原三类附件到本地目录
    //
    // 头像、日记图片、录音都要落盘，否则正文里的引用会失效。
    final avatarMap = await _restoreFiles(
      archive,
      zipPrefix: 'avatars',
      localDirName: 'avatars',
      allowedExtensions: const [
        '.jpg', '.jpeg', '.png', '.webp', '.heic', '.gif',
      ],
    );

    final imageMap = await _restoreFiles(
      archive,
      zipPrefix: 'diary_images',
      localDirName: 'diary_images',
      allowedExtensions: const ['.webp', '.jpg', '.jpeg', '.png'],
    );

    final recordingMap = await _restoreFiles(
      archive,
      zipPrefix: 'recordings',
      localDirName: 'recordings',
      allowedExtensions: const ['.m4a', '.aac', '.mp3', '.wav'],
    );

    // 任意类型的附件（PDF、Word、表格等）
    final attachmentMap = await _restoreFiles(
      archive,
      zipPrefix: 'attachments',
      localDirName: 'attachments',
      allowedExtensions: const [],
    );

    // 6. 还原数据
    final personsJson = json['persons'] as List? ?? [];
    final diariesJson = json['diaries'] as List? ?? [];
    final rulesJson = json['reminderRules'] as Map<String, dynamic>? ?? {};

    final existing = await _personRepo.watchAll().first;
    final existingKeys = existing
        .map((p) => '${p.displayName}|${p.birthMonth}|${p.birthDay}')
        .toSet();

    final idMap = <int, int>{};
    var importedPersons = 0;
    var skippedInvalid = 0;

    for (final pj in personsJson) {
      final p = _personFromJson(
        pj as Map<String, dynamic>,
        avatarMap: avatarMap,
      );

      // 校验生日合法性
      if (!Person.isValidDate(p.birthMonth, p.birthDay)) {
        skippedInvalid++;
        continue;
      }

      final key = '${p.displayName}|${p.birthMonth}|${p.birthDay}';
      if (existingKeys.contains(key)) continue;

      final oldId = p.id;
      final newId = await _personRepo.create(p);
      idMap[oldId] = newId;
      importedPersons++;
      existingKeys.add(key);
    }

    // 提醒规则
    for (final entry in rulesJson.entries) {
      final oldId = int.tryParse(entry.key);
      if (oldId == null) continue;
      final newId = idMap[oldId];
      if (newId == null) continue;

      for (final rj in entry.value as List) {
        final rule = _ruleFromJson(rj as Map<String, dynamic>);
        await _personRepo.addRule(
          ReminderRule(
            id: 0,
            personId: newId,
            offsetDays: rule.offsetDays,
            minuteOfDay: rule.minuteOfDay,
            enabled: rule.enabled,
          ),
        );
      }
    }

    // 日记
    final existingDiaries = await _diaryRepo.watchAll().first;
    final diaryKeys = existingDiaries
        .map((d) => '${d.entryDate.toIso8601String()}|${d.content}')
        .toSet();

    var importedDiaries = 0;
    for (final dj in diariesJson) {
      var d = _diaryFromJson(dj as Map<String, dynamic>);

      // 重写 Delta 里的图片路径：
      // 还原后文件名带了时间戳前缀，旧路径已失效。
      // 不重写的话图片会显示「文件不存在」。
      final rewritten = _rewriteDeltaPaths(d.contentDelta, imageMap);
      if (rewritten != d.contentDelta) {
        d = d.copyWith(contentDelta: rewritten);
      }

      final key = '${d.entryDate.toIso8601String()}|${d.content}';
      if (diaryKeys.contains(key)) continue;

      await _diaryRepo.create(d);
      importedDiaries++;
      diaryKeys.add(key);
    }

    return RestoreResult(
      personCount: importedPersons,
      diaryCount: importedDiaries,
      avatarCount: avatarMap.length,
      warning: _buildWarning(version, skippedInvalid),
    );
  }

  /// 解密。
  Future<Uint8List> _decrypt(Uint8List data, String password) async {
    // 布局：salt(16) | nonce(12) | ciphertext | mac(16)
    if (data.length < 44) {
      throw const BackupException('文件不完整');
    }

    final salt = data.sublist(0, 16);
    final nonce = data.sublist(16, 28);
    final macBytes = data.sublist(data.length - 16);
    final cipherText = data.sublist(28, data.length - 16);

    final key = await _deriveKey(password, salt);

    final secretBox = SecretBox(
      cipherText,
      nonce: nonce,
      mac: Mac(macBytes),
    );

    try {
      final plain = await _algorithm.decrypt(
        secretBox,
        secretKey: key,
      );
      return Uint8List.fromList(plain);
    } catch (e) {
      // GCM 认证失败 = 密码错误或文件被篡改
      throw const BackupException(
        '密码错误，或文件已损坏。\n'
        '请确认密码是否与导出时一致。',
      );
    }
  }

  /// 派生密钥。
  Future<SecretKey> _deriveKey(String password, List<int> salt) async {
    return _kdf.deriveKey(
      secretKey: SecretKey(utf8.encode(password)),
      nonce: salt,
    );
  }

  /// 把备份里的头像还原到本地目录。
  /// 还原 ZIP 里某一类附件到本地目录。
  ///
  /// 返回「备份内文件名 → 本地新路径」的映射。
  Future<Map<String, String>> _restoreFiles(
    Archive archive, {
    required String zipPrefix,
    required String localDirName,
    required List<String> allowedExtensions,
  }) async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/$localDirName');
    if (!dir.existsSync()) dir.createSync(recursive: true);

    final prefix = '$zipPrefix/';
    final map = <String, String>{};

    for (final file in archive.files) {
      if (!file.name.startsWith(prefix)) continue;
      if (file.isFile == false) continue;

      final name = file.name.substring(prefix.length);
      if (name.isEmpty) continue;

      // 只接受预期扩展名，防止解出奇怪文件
      final dot = name.lastIndexOf('.');
      if (dot < 0) continue;
      final ext = name.substring(dot).toLowerCase();
      if (!allowedExtensions.contains(ext)) continue;

      // 加时间戳前缀避免与现有文件重名
      final target = File(
        '${dir.path}/${DateTime.now().millisecondsSinceEpoch}_$name',
      );

      try {
        await target.writeAsBytes(file.content as List<int>);
        map[name] = target.path;
      } catch (e) {
        debugPrint('写入附件失败 $name: $e');
      }
    }

    return map;
  }

  /// 把日记 Delta 里的旧图片路径替换为还原后的新路径。
  ///
  /// 因为本地目录文件名会被加上时间戳前缀，
  /// 原始路径在还原后已失效，不改的话图片显示不出来。
  static String _rewriteDeltaPaths(
    String? deltaRaw,
    Map<String, String> imageMap,
  ) {
    if (deltaRaw == null || deltaRaw.isEmpty) return deltaRaw ?? '';

    try {
      final delta = jsonDecode(deltaRaw) as List;
      var changed = false;

      for (final op in delta) {
        if (op is! Map) continue;
        final insert = op['insert'];
        if (insert is Map && insert.containsKey('image')) {
          final oldPath = insert['image'];
          if (oldPath is! String || oldPath.isEmpty) continue;

          final key = _attachmentKey(oldPath);
          final newPath = imageMap[key];
          if (newPath != null && newPath != oldPath) {
            insert['image'] = newPath;
            changed = true;
          }
        }
      }

      if (!changed) return deltaRaw;
      return jsonEncode(delta);
    } catch (e) {
      debugPrint('重写 Delta 图片路径失败: $e');
      return deltaRaw;
    }
  }


  // ═══════════════════════════════════════════════════════════
  //  工具
  // ═══════════════════════════════════════════════════════════

  /// 密码学安全的随机字节。
  ///
  /// 用 [Random.secure] 而非普通 Random——后者是伪随机，
  /// 种子可被推测，绝不能用于密码学。
  static Uint8List _randomBytes(int length) {
    final random = Random.secure();
    final out = Uint8List(length);
    for (var i = 0; i < length; i++) {
      out[i] = random.nextInt(256);
    }
    return out;
  }

  static String _timestamp(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${t.year}${two(t.month)}${two(t.day)}-'
        '${two(t.hour)}${two(t.minute)}';
  }

  /// 在录音目录里按文件名查找。
  ///
  /// 录音统一放在 documents/recordings/ 下，
  /// 备份里只记文件名，还原时按同样规则拼回路径。
  Future<String?> _findRecording(String name) async {
    final docs = await getApplicationDocumentsDirectory();
    final file = File('/recordings/');
    if (await file.exists()) return file.path;
    return null;
  }

  /// 头像在备份内的文件名。
  static String _attachmentKey(String path) => path.split('/').last.split('\\').last;

  static String? _buildWarning(int version, int skipped) {
    final parts = <String>[];
    if (version < kBackupFormatVersion) {
      parts.add('备份来自旧版本，部分字段可能缺失');
    }
    if (skipped > 0) {
      parts.add('有 $skipped 条记录生日无效，已跳过');
    }
    return parts.isEmpty ? null : parts.join('；');
  }

  // ── 序列化 ──────────────────────────────────────────────────

  static Map<String, dynamic> _personToJson(Person p) => {
        'id': p.id,
        'kind': p.kind.name,
        'displayName': p.displayName,
        'originalName': p.originalName,
        'aliases': p.aliases,
        'avatarKey':
            p.avatarPath == null ? null : _attachmentKey(p.avatarPath!),
        'avatarUrl': p.avatarUrl,
        'source': p.source.name,
        'sourceId': p.sourceId,
        'birthMonth': p.birthMonth,
        'birthDay': p.birthDay,
        'birthYear': p.birthYear,
        'isFavorite': p.isFavorite,
        'note': p.note,
        'createdAt': p.createdAt.toIso8601String(),
      };

  static Person _personFromJson(
    Map<String, dynamic> j, {
    required Map<String, String> avatarMap,
  }) {
    final now = DateTime.now();
    final avatarKey = j['avatarKey'] as String?;

    return Person(
      id: (j['id'] as int?) ?? 0,
      kind: PersonKind.values.firstWhere(
        (e) => e.name == j['kind'],
        orElse: () => PersonKind.anime,
      ),
      displayName: j['displayName'] as String? ?? '未命名',
      originalName: j['originalName'] as String?,
      aliases: (j['aliases'] as List?)?.cast<String>() ?? const [],
      // 头像还原到新路径
      avatarPath: avatarKey == null ? null : avatarMap[avatarKey],
      avatarUrl: j['avatarUrl'] as String?,
      source: PersonSource.values.firstWhere(
        (e) => e.name == j['source'],
        orElse: () => PersonSource.manual,
      ),
      sourceId: j['sourceId'] as String?,
      birthMonth: j['birthMonth'] as int? ?? 1,
      birthDay: j['birthDay'] as int? ?? 1,
      birthYear: j['birthYear'] as int?,
      isFavorite: j['isFavorite'] as bool? ?? false,
      note: j['note'] as String?,
      createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '') ?? now,
      updatedAt: now,
    );
  }

  static Map<String, dynamic> _ruleToJson(ReminderRule r) => {
        'offsetDays': r.offsetDays,
        'minuteOfDay': r.minuteOfDay,
        'enabled': r.enabled,
      };

  static ReminderRule _ruleFromJson(Map<String, dynamic> j) => ReminderRule(
        id: 0,
        personId: 0,
        offsetDays: j['offsetDays'] as int? ?? 0,
        minuteOfDay: j['minuteOfDay'] as int? ?? 540,
        enabled: j['enabled'] as bool? ?? true,
      );

  static Map<String, dynamic> _diaryToJson(DiaryEntry d) => {
        'entryDate': d.entryDate.toIso8601String(),
        'title': d.title,
        'content': d.content,
        'contentDelta': d.contentDelta,
        'mood': d.mood?.name,
        'createdAt': d.createdAt.toIso8601String(),
      };

  static DiaryEntry _diaryFromJson(Map<String, dynamic> j) {
    final now = DateTime.now();
    return DiaryEntry(
      id: 0,
      entryDate: DateTime.tryParse(j['entryDate'] as String? ?? '') ?? now,
      title: j['title'] as String?,
      content: j['content'] as String? ?? '',
      contentDelta: j['contentDelta'] as String?,
      mood: DiaryMood.values.where((e) => e.name == j['mood']).firstOrNull,
      createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '') ?? now,
      updatedAt: now,
    );
  }

}
