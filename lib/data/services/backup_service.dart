/// 数据备份的导出与导入。
///
/// ═══════════════════════════════════════════════════════════════
///  备份内容
/// ═══════════════════════════════════════════════════════════════
///
/// 导出为一个 JSON 文件，包含：
///   · 全部人物（含生日、别名、备注、头像 URL）
///   · 全部提醒规则
///   · 全部普通日记
///
/// **加密日记不在其中**——它本身是加密库，且打开需要密码，
/// 另行由系统文件管理器整体拷贝。
///
/// ═══════════════════════════════════════════════════════════════
///  为什么用 JSON 而不是直接拷 .db
/// ═══════════════════════════════════════════════════════════════
///
/// 直接拷 SQLite 文件的问题：scheme 版本变化后旧文件无法被新版本读取，
/// 且用户拿到一个 .db 文件也不知道里面是什么。
///
/// JSON 是公开格式、可读、可跨版本迁移，也便于用户自查。
library;

import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../../domain/models/diary_entry.dart';
import '../../domain/models/person.dart';
import '../../domain/models/reminder_rule.dart';
import '../repositories/diary_repository.dart';
import '../repositories/person_repository.dart';

/// 备份文件格式版本。
///
/// 结构变更时必须递增，导入时据此判断能否兼容。
const int kBackupFormatVersion = 1;

/// 一次导出的结果。
class BackupResult {
  /// 创建结果。
  const BackupResult({
    required this.filePath,
    required this.personCount,
    required this.diaryCount,
    required this.byteSize,
  });

  /// 备份文件路径。
  final String filePath;

  /// 人物数量。
  final int personCount;

  /// 日记数量。
  final int diaryCount;

  /// 文件大小（字节）。
  final int byteSize;
}

/// 一次导入的结果。
class RestoreResult {
  /// 创建结果。
  const RestoreResult({
    required this.personCount,
    required this.diaryCount,
    this.warning,
  });

  /// 导入的人物数。
  final int personCount;

  /// 导入的日记数。
  final int diaryCount;

  /// 警告（如版本不匹配）。
  final String? warning;
}

/// 备份服务。
class BackupService {
  /// 创建服务。
  BackupService({
    required PersonRepository personRepository,
    required DiaryRepository diaryRepository,
  })  : _personRepo = personRepository,
        _diaryRepo = diaryRepository;

  final PersonRepository _personRepo;
  final DiaryRepository _diaryRepo;

  /// 导出全部数据到用户选择的位置。
  ///
  /// ═══════════════════════════════════════════════════════════
  ///  为什么用系统文件选择器（SAF）
  /// ═══════════════════════════════════════════════════════════
  ///
  /// 旧做法：写死到应用私有目录 `Android/data/.../files/backups/`。
  /// 问题：
  /// · 用户在文件管理器里**很难找到这个路径**
  ///   （Android 11+ 连 Android/data 都不让随便进）
  /// · 无法存到 SD 卡、网盘同步目录
  /// · 卸载应用时备份跟着被删，失去备份的意义
  ///
  /// 新做法：调用系统「保存文件」界面，让用户自己选目录。
  /// 这是 Android 的标准做法，也是用户预期的行为。
  ///
  /// 通过 [FilePicker.platform.saveFile] 实现，它内部使用
  /// Android 的 Storage Access Framework，无需申请存储权限。
  Future<BackupResult?> exportToUserLocation() async {
    final persons = await _personRepo.watchAll().first;
    final diaries = await _diaryRepo.watchAll().first;

    // 收集提醒规则
    final rulesByPerson = <int, List<ReminderRule>>{};
    for (final p in persons) {
      final rules = await _personRepo.rulesOf(p.id);
      if (rules.isNotEmpty) rulesByPerson[p.id] = rules;
    }

    final now = DateTime.now();
    final stamp = '${now.year}'
        '${now.month.toString().padLeft(2, '0')}'
        '${now.day.toString().padLeft(2, '0')}-'
        '${now.hour.toString().padLeft(2, '0')}'
        '${now.minute.toString().padLeft(2, '0')}';

    final payload = {
      'formatVersion': kBackupFormatVersion,
      'app': 'sui-jian',
      'exportedAt': now.toUtc().toIso8601String(),
      'counts': {
        'persons': persons.length,
        'diaries': diaries.length,
      },
      'persons': persons.map(_personToJson).toList(),
      'reminderRules': {
        for (final entry in rulesByPerson.entries)
          entry.key.toString(): entry.value.map(_ruleToJson).toList(),
      },
      'diaries': diaries.map(_diaryToJson).toList(),
    };

    final jsonText = const JsonEncoder.withIndent(' ').convert(payload);
    final bytes = utf8.encode(jsonText);

    // 让系统弹出「保存到」界面。
    //
    // file_picker 13.x 的 API 变化：
    // · saveFile 改成**静态方法**（不再是 FilePicker.platform.saveFile）
    // · 返回 Uri? 而非 String?
    // · 用 mimeType 而非 type + allowedExtensions
    final savedUri = await FilePicker.saveFile(
      dialogTitle: '选择备份保存位置',
      fileName: 'sui-jian-backup-$stamp.json',
      bytes: bytes,
      mimeType: 'application/json',
    );

    // 用户取消
    if (savedUri == null) return null;

    return BackupResult(
      filePath: savedUri.toString(),
      personCount: persons.length,
      diaryCount: diaries.length,
      byteSize: bytes.length,
    );
  }

  /// 导出到应用私有目录（保留作为快速备份的兜底）。
  Future<BackupResult> export() async {
    final persons = await _personRepo.watchAll().first;
    final diaries = await _diaryRepo.watchAll().first;

    // 收集提醒规则
    final rulesByPerson = <int, List<ReminderRule>>{};
    for (final p in persons) {
      final rules = await _personRepo.rulesOf(p.id);
      if (rules.isNotEmpty) rulesByPerson[p.id] = rules;
    }

    final dir = await getApplicationDocumentsDirectory();
    final backupDir = Directory('${dir.path}/backups');
    if (!backupDir.existsSync()) {
      backupDir.createSync(recursive: true);
    }

    final now = DateTime.now();
    final stamp = '${now.year}'
        '${now.month.toString().padLeft(2, '0')}'
        '${now.day.toString().padLeft(2, '0')}-'
        '${now.hour.toString().padLeft(2, '0')}'
        '${now.minute.toString().padLeft(2, '0')}';

    final file = File('${backupDir.path}/sui-jian-backup-$stamp.json');

    final payload = {
      'formatVersion': kBackupFormatVersion,
      'app': 'sui-jian',
      'exportedAt': now.toUtc().toIso8601String(),
      'counts': {
        'persons': persons.length,
        'diaries': diaries.length,
      },
      'persons': persons.map(_personToJson).toList(),
      'reminderRules': {
        for (final entry in rulesByPerson.entries)
          entry.key.toString(): entry.value.map(_ruleToJson).toList(),
      },
      'diaries': diaries.map(_diaryToJson).toList(),
    };

    final jsonText = const JsonEncoder.withIndent(' ').convert(payload);
    file.writeAsStringSync(jsonText);

    return BackupResult(
      filePath: file.path,
      personCount: persons.length,
      diaryCount: diaries.length,
      byteSize: file.lengthSync(),
    );
  }

  /// 从 JSON 文本导入（供系统文件选择器使用）。
  ///
  /// 与 [import] 的区别：那个接收文件路径，本方法接收已读出的文本。
  /// 用文本可以避开 SAF 返回的 content:// URI 无法直接读文件的问题。
  Future<RestoreResult> importFromJson(String jsonText) async {
    final Map<String, dynamic> json;
    try {
      json = jsonDecode(jsonText) as Map<String, dynamic>;
    } catch (e) {
      throw const BackupException('文件格式不正确，无法解析');
    }

    // 校验是不是本应用的备份
    if (json['app'] != 'sui-jian') {
      throw const BackupException(
        '这不是岁笺的备份文件。请选择导出的 .json 备份。',
      );
    }

    final version = json['formatVersion'] as int?;
    if (version == null) {
      throw const BackupException('缺少格式版本信息');
    }
    if (version > kBackupFormatVersion) {
      throw const BackupException('备份文件来自更新版本的应用，请先升级');
    }

    final personsJson = json['persons'] as List? ?? [];
    final diariesJson = json['diaries'] as List? ?? [];
    final rulesJson = json['reminderRules'] as Map<String, dynamic>? ?? {};

    // 载入现有数据用于去重
    final existing = await _personRepo.watchAll().first;
    final existingKeys = existing
        .map((p) => '${p.displayName}|${p.birthMonth}|${p.birthDay}')
        .toSet();

    final idMap = <int, int>{}; // 旧 ID → 新 ID
    var importedPersons = 0;
    var skippedInvalid = 0;

    for (final pj in personsJson) {
      final p = _personFromJson(pj as Map<String, dynamic>);

      // ═══════════════════════════════════════════════════════
      //  校验生日合法性
      // ═══════════════════════════════════════════════════════
      //
      // 备份里可能含有 month=0 / day=0 的坏数据——
      // 这些来自早期版本的「搜索结果占位值」被误存。
      // 直接跳过，不要让坏数据继续传播。
      if (p.birthMonth < 1 ||
          p.birthMonth > 12 ||
          p.birthDay < 1 ||
          p.birthDay > _daysInMonth(p.birthMonth)) {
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

    // 恢复提醒规则（映射到新 ID）
    for (final entry in rulesJson.entries) {
      final oldPersonId = int.tryParse(entry.key);
      if (oldPersonId == null) continue;
      final newPersonId = idMap[oldPersonId];
      if (newPersonId == null) continue;

      for (final rj in entry.value as List) {
        final rule = _ruleFromJson(rj as Map<String, dynamic>);
        await _personRepo.addRule(
          ReminderRule(
            id: 0,
            personId: newPersonId,
            offsetDays: rule.offsetDays,
            minuteOfDay: rule.minuteOfDay,
            enabled: rule.enabled,
          ),
        );
      }
    }

    // 恢复日记（按内容去重）
    final existingDiaries = await _diaryRepo.watchAll().first;
    final diaryKeys = existingDiaries
        .map((d) => '${d.entryDate.toIso8601String()}|${d.content}')
        .toSet();

    var importedDiaries = 0;
    for (final dj in diariesJson) {
      final d = _diaryFromJson(dj as Map<String, dynamic>);
      final key = '${d.entryDate.toIso8601String()}|${d.content}';
      if (diaryKeys.contains(key)) continue;

      await _diaryRepo.create(d);
      importedDiaries++;
      diaryKeys.add(key);
    }

    return RestoreResult(
      personCount: importedPersons,
      diaryCount: importedDiaries,
      warning: _buildWarning(version, skippedInvalid),
    );
  }

  static String? _buildWarning(int version, int skippedInvalid) {
    final parts = <String>[];
    if (version < kBackupFormatVersion) {
      parts.add('备份文件来自旧版本，部分字段可能缺失');
    }
    if (skippedInvalid > 0) {
      parts.add('有 $skippedInvalid 条记录的生日无效，已跳过');
    }
    return parts.isEmpty ? null : parts.join('；');
  }

  /// 某月的天数（闰年按 29 天算）。
  static int _daysInMonth(int month) {
    const days = [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
    if (month < 1 || month > 12) return 0;
    return days[month - 1];
  }

  /// 从 JSON 文件导入。
  ///
  /// **默认采用「合并」策略**：已存在的人物（按名字+生日判断）会跳过，
  /// 不覆盖用户现有数据。这样误操作导入不会造成数据丢失。
  Future<RestoreResult> import(String filePath) async {
    final file = File(filePath);
    if (!file.existsSync()) {
      throw const BackupException('文件不存在');
    }

    final Map<String, dynamic> json;
    try {
      json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    } catch (e) {
      throw const BackupException('文件格式不正确，无法解析');
    }

    // 版本检查
    final version = json['formatVersion'] as int?;
    if (version == null) {
      throw const BackupException('缺少格式版本信息');
    }
    if (version > kBackupFormatVersion) {
      throw const BackupException('备份文件来自更新版本的应用，请先升级');
    }

    final personsJson = json['persons'] as List? ?? [];
    final diariesJson = json['diaries'] as List? ?? [];
    final rulesJson =
        json['reminderRules'] as Map<String, dynamic>? ?? {};

    // 载入现有数据用于去重
    final existing = await _personRepo.watchAll().first;
    final existingKeys = existing
        .map((p) => '${p.displayName}|${p.birthMonth}|${p.birthDay}')
        .toSet();

    final idMap = <int, int>{}; // 旧 ID → 新 ID
    var importedPersons = 0;

    for (final pj in personsJson) {
      final p = _personFromJson(pj as Map<String, dynamic>);
      final key = '${p.displayName}|${p.birthMonth}|${p.birthDay}';
      if (existingKeys.contains(key)) continue;

      final oldId = p.id;
      final newId = await _personRepo.create(p);
      idMap[oldId] = newId;
      importedPersons++;
      existingKeys.add(key);
    }

    // 恢复提醒规则（映射到新 ID）
    for (final entry in rulesJson.entries) {
      final oldPersonId = int.tryParse(entry.key);
      if (oldPersonId == null) continue;
      final newPersonId = idMap[oldPersonId];
      if (newPersonId == null) continue;

      for (final rj in entry.value as List) {
        final rule = _ruleFromJson(rj as Map<String, dynamic>);
        await _personRepo.addRule(
          ReminderRule(
            id: 0,
            personId: newPersonId,
            offsetDays: rule.offsetDays,
            minuteOfDay: rule.minuteOfDay,
            enabled: rule.enabled,
          ),
        );
      }
    }

    // 恢复日记（按内容去重）
    final existingDiaries = await _diaryRepo.watchAll().first;
    final diaryKeys = existingDiaries
        .map((d) => '${d.entryDate.toIso8601String()}|${d.content}')
        .toSet();

    var importedDiaries = 0;
    for (final dj in diariesJson) {
      final d = _diaryFromJson(dj as Map<String, dynamic>);
      final key = '${d.entryDate.toIso8601String()}|${d.content}';
      if (diaryKeys.contains(key)) continue;

      await _diaryRepo.create(d);
      importedDiaries++;
      diaryKeys.add(key);
    }

    return RestoreResult(
      personCount: importedPersons,
      diaryCount: importedDiaries,
      warning: version < kBackupFormatVersion
          ? '备份文件来自旧版本，部分字段可能缺失'
          : null,
    );
  }

  /// 列出已有的备份文件。
  Future<List<FileSystemEntity>> listBackups() async {
    final dir = await getApplicationDocumentsDirectory();
    final backupDir = Directory('${dir.path}/backups');
    if (!backupDir.existsSync()) return [];
    final files = backupDir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))
        .toList()
      ..sort((a, b) => b.path.compareTo(a.path));
    return files;
  }

  // ── 序列化 ──────────────────────────────────────────────────

  static Map<String, dynamic> _personToJson(Person p) => {
        'id': p.id,
        'kind': p.kind.name,
        'displayName': p.displayName,
        'originalName': p.originalName,
        'aliases': p.aliases,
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

  static Person _personFromJson(Map<String, dynamic> j) {
    final now = DateTime.now();
    return Person(
      id: (j['id'] as int?) ?? 0,
      kind: PersonKind.values.firstWhere(
        (e) => e.name == j['kind'],
        orElse: () => PersonKind.anime,
      ),
      displayName: j['displayName'] as String? ?? '未命名',
      originalName: j['originalName'] as String?,
      aliases: (j['aliases'] as List?)?.cast<String>() ?? const [],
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
        'mood': d.mood?.name,
        'createdAt': d.createdAt.toIso8601String(),
      };

  static DiaryEntry _diaryFromJson(Map<String, dynamic> j) {
    final now = DateTime.now();
    return DiaryEntry(
      id: 0,
      entryDate:
          DateTime.tryParse(j['entryDate'] as String? ?? '') ?? now,
      title: j['title'] as String?,
      content: j['content'] as String? ?? '',
      mood: DiaryMood.values
          .where((e) => e.name == j['mood'])
          .firstOrNull,
      createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '') ?? now,
      updatedAt: now,
    );
  }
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
