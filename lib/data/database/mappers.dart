/// 数据模型与数据库行之间的映射。
///
/// drift 生成的行对象（如 `PersonRow`）属于数据层细节，
/// 不应泄漏到 `domain/` 与 `features/`。
/// 本文件负责两者之间的双向转换。
///
/// **注意**：本文件依赖 drift 生成代码 `app_database.g.dart`。
/// 在未执行 `dart run build_runner build` 之前，
/// 相关行类型不存在，因此这里先以「表定义 + 手写映射」的形式
/// 给出转换逻辑骨架，待生成器跑通后补充类型引用。
///
/// 关联：`docs/09-数据模型.md`
library;

import '../../domain/models/diary_entry.dart';
import '../../domain/models/person.dart';
import '../../domain/models/reminder_rule.dart';

/// 枚举与数据库存储字符串之间的转换。
///
/// 数据库里存字符串而非整数，是为了让数据在不查文档的情况下可读，
/// 也便于直接导 JSON 备份。
abstract final class EnumCodec {
  /// [PersonKind] ↔ 存储值。
  static String personKindToDb(PersonKind kind) => kind.name;

  /// 存储值 → [PersonKind]，未知值回退为 [PersonKind.real]。
  static PersonKind personKindFromDb(String? value) {
    return switch (value) {
      'anime' => PersonKind.anime,
      _ => PersonKind.real,
    };
  }

  /// [PersonSource] ↔ 存储值。
  static String personSourceToDb(PersonSource source) => source.name;

  /// 存储值 → [PersonSource]，未知值回退为 [PersonSource.manual]。
  static PersonSource personSourceFromDb(String? value) {
    return switch (value) {
      'bgm' => PersonSource.bgm,
      'anilist' => PersonSource.anilist,
      'jikan' => PersonSource.jikan,
      _ => PersonSource.manual,
    };
  }

  /// [DiaryMood] ↔ 存储值，null 保持 null。
  static String? diaryMoodToDb(DiaryMood? mood) => mood?.name;

  /// 存储值 → [DiaryMood]。
  static DiaryMood? diaryMoodFromDb(String? value) =>
      DiaryMood.fromName(value);
}

/// 日期与数据库存储格式之间的转换。
abstract final class DateCodec {
  /// 把日期编码为 `YYYY-MM-DD`。
  ///
  /// 使用该格式的原因：SQLite 中文本的字典序等于时间序，
  /// 因此 `ORDER BY entry_date DESC` 可直接得到正确的时间倒序。
  static String toDateString(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// 解析 `YYYY-MM-DD`，失败时抛 [FormatException]。
  static DateTime fromDateString(String value) {
    final parts = value.split('-');
    if (parts.length != 3) {
      throw FormatException('日期格式应为 YYYY-MM-DD', value);
    }
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) {
      throw FormatException('日期包含非数字部分', value);
    }
    return DateTime(y, m, d);
  }

  /// `DateTime` → epoch 毫秒（用于 `created_at` / `updated_at`）。
  static int toEpochMs(DateTime dt) => dt.millisecondsSinceEpoch;

  /// epoch 毫秒 → `DateTime`（本地时区）。
  static DateTime fromEpochMs(int ms) =>
      DateTime.fromMillisecondsSinceEpoch(ms);
}

/// 别名列表与 JSON 字符串之间的转换。
///
/// 数据库中存 `TEXT`（JSON 数组字符串）而非关联表，
/// 因为别名只用于搜索匹配，没有独立查询需求。
abstract final class AliasCodec {
  /// 把别名列表编码为 JSON 字符串；空列表返回 null（节省空间）。
  static String? toDb(List<String> aliases) {
    final cleaned = aliases
        .map((a) => a.trim())
        .where((a) => a.isNotEmpty)
        .toList();
    if (cleaned.isEmpty) return null;
    // 简单的手工序列化：别名不含特殊字符，但仍需转义引号与反斜杠。
    final escaped = cleaned.map(_escapeJson).map((a) => '"$a"').join(',');
    return '[$escaped]';
  }

  /// 从 JSON 字符串解析别名列表；解析失败时返回空列表。
  ///
  /// 容错优先：别名只是搜索辅助，不应因脏数据导致整个列表加载失败。
  static List<String> fromDb(String? value) {
    if (value == null || value.isEmpty) return const [];
    final trimmed = value.trim();
    if (!trimmed.startsWith('[') || !trimmed.endsWith(']')) {
      return const [];
    }

    final inner = trimmed.substring(1, trimmed.length - 1).trim();
    if (inner.isEmpty) return const [];

    final result = <String>[];
    final buf = StringBuffer();
    var inString = false;
    var escaped = false;

    for (var i = 0; i < inner.length; i++) {
      final ch = inner[i];
      if (escaped) {
        buf.write(ch);
        escaped = false;
        continue;
      }
      if (ch == r'\') {
        escaped = true;
        continue;
      }
      if (ch == '"') {
        if (inString) {
          result.add(buf.toString());
          buf.clear();
          inString = false;
        } else {
          inString = true;
        }
        continue;
      }
      if (inString) buf.write(ch);
    }

    return result;
  }

  static String _escapeJson(String s) =>
      s.replaceAll(r'\', r'\\').replaceAll('"', r'\"');
}

/// [Person] 与数据库字段之间的映射辅助。
///
/// 提供「从散字段构造 Person」与「从 Person 提取字段」的转换，
/// 避免在各处重复写字段名。
extension PersonMapping on Person {
  /// 用于数据库写入的字段快照。
  Map<String, Object?> toDbValues() => {
        'kind': EnumCodec.personKindToDb(kind),
        'display_name': displayName,
        'original_name': originalName,
        'aliases': AliasCodec.toDb(aliases),
        'avatar_path': avatarPath,
        'avatar_url': avatarUrl,
        'source': EnumCodec.personSourceToDb(source),
        'source_id': sourceId,
        'birth_month': birthMonth,
        'birth_day': birthDay,
        'birth_year': birthYear,
        'is_favorite': isFavorite ? 1 : 0,
        'note': note,
        'created_at': DateCodec.toEpochMs(createdAt),
        'updated_at': DateCodec.toEpochMs(updatedAt),
      };
}

/// [ReminderRule] 的映射辅助。
extension ReminderRuleMapping on ReminderRule {
  /// 用于数据库写入的字段快照。
  Map<String, Object?> toDbValues() => {
        'person_id': personId,
        'offset_days': offsetDays,
        'minute_of_day': minuteOfDay,
        'enabled': enabled ? 1 : 0,
      };
}

/// [DiaryEntry] 的映射辅助。
extension DiaryEntryMapping on DiaryEntry {
  /// 用于数据库写入的字段快照。
  Map<String, Object?> toDbValues() => {
        'entry_date': DateCodec.toDateString(entryDate),
        'title': title,
        'content': content,
        'mood': EnumCodec.diaryMoodToDb(mood),
        'created_at': DateCodec.toEpochMs(createdAt),
        'updated_at': DateCodec.toEpochMs(updatedAt),
      };
}
