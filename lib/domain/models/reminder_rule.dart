/// 提醒规则的领域模型。
///
/// **纯 Dart**，不依赖 Flutter。
///
/// 对应数据表 `reminder_rules`，见 `docs/09-数据模型.md`。
library;

/// 一条提醒规则。
///
/// 一条规则描述「在某人生日前 [offsetDays] 天的 [minuteOfDay] 时刻提醒」。
/// 同一个人可以有多条规则（如提前 3 天、提前 1 天、当天各一条）。
class ReminderRule {
  /// 创建一条提醒规则。
  const ReminderRule({
    required this.id,
    required this.personId,
    required this.offsetDays,
    required this.minuteOfDay,
    this.enabled = true,
  });

  /// 主键。
  final int id;

  /// 关联的人物 ID。
  final int personId;

  /// 提前天数。`0` 表示当天。
  final int offsetDays;

  /// 当天第几分钟触发（0–1439）。
  ///
  /// 使用整数而非字符串，便于排序与比较。
  /// 例如 `540` 表示 09:00。
  final int minuteOfDay;

  /// 是否启用。
  final bool enabled;

  /// 触发时刻的小时部分。
  int get hour => minuteOfDay ~/ 60;

  /// 触发时刻的分钟部分。
  int get minute => minuteOfDay % 60;

  /// 「HH:mm」格式化字符串。
  String get timeLabel =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  /// 人类可读的规则描述，如「提前 3 天 09:00」「当天 09:00」。
  String get label {
    final when = offsetDays == 0 ? '当天' : '提前 $offsetDays 天';
    return '$when $timeLabel';
  }

  /// 复制并修改部分字段。
  ReminderRule copyWith({
    int? id,
    int? personId,
    int? offsetDays,
    int? minuteOfDay,
    bool? enabled,
  }) {
    return ReminderRule(
      id: id ?? this.id,
      personId: personId ?? this.personId,
      offsetDays: offsetDays ?? this.offsetDays,
      minuteOfDay: minuteOfDay ?? this.minuteOfDay,
      enabled: enabled ?? this.enabled,
    );
  }

  @override
  String toString() =>
      'ReminderRule(id: $id, personId: $personId, $label, enabled: $enabled)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is ReminderRule && other.id == id);

  @override
  int get hashCode => id.hashCode;
}
