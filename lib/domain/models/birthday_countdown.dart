/// 生日显示的语义化描述。
///
/// 把「距下次生日 N 天」这个数字翻译成用户能快速理解的自然语言。
/// 单独抽出来是为了让 UI 与提醒文案共用同一套规则，
/// 避免两处各写一遍导致不一致。
///
/// **纯 Dart**，不依赖 Flutter。
library;

/// 生日的临近程度。
enum BirthdayProximity {
  /// 今天生日。
  today,

  /// 明天生日。
  tomorrow,

  /// 还有 N 天（N >= 2）。
  upcoming,

  /// 距离较远（默认 > 30 天），UI 可弱化展示。
  distant,

  /// 已过（今年已过，仍在可回顾范围内）。
  passed,
}

/// 生日倒计时的语义化描述。
class BirthdayCountdown {
  /// 创建倒计时描述。
  const BirthdayCountdown({
    required this.days,
    required this.proximity,
  });

  /// 距下次生日的天数。
  ///
  /// - `0` 表示今天
  /// - 恒为非负数
  final int days;

  /// 临近程度。
  final BirthdayProximity proximity;

  /// 是否就是今天。
  bool get isToday => days == 0;

  /// 是否在 7 天内（用于「即将到来」分组）。
  bool get isWithinWeek => days <= 7;

  /// 主标题文案。
  ///
  /// - 今天 → `今天生日`
  /// - 明天 → `明天生日`
  /// - 其它 → `还有 N 天`
  String get headline {
    if (days == 0) return '今天生日';
    if (days == 1) return '明天生日';
    return '还有 $days 天';
  }

  /// 用于通知标题的文案（更完整）。
  String headlineFor(String name) {
    if (days == 0) return '今天是 $name 的生日';
    if (days == 1) return '明天是 $name 的生日';
    return '还有 $days 天是 $name 的生日';
  }

  /// 用于通知正文的文案。
  String get body {
    if (days == 0) return '别忘了送上祝福';
    if (days == 1) return '还有一天，记得提前准备';
    return '距离生日还有 $days 天';
  }

  /// 根据天数创建描述。
  ///
  /// [distantThreshold] 用于界定「较远」的边界，默认 30 天。
  factory BirthdayCountdown.fromDays(
    int days, {
    int distantThreshold = 30,
  }) {
    if (days < 0) {
      throw ArgumentError.value(days, 'days', '天数不能为负数');
    }

    final BirthdayProximity proximity;
    if (days == 0) {
      proximity = BirthdayProximity.today;
    } else if (days == 1) {
      proximity = BirthdayProximity.tomorrow;
    } else if (days > distantThreshold) {
      proximity = BirthdayProximity.distant;
    } else {
      proximity = BirthdayProximity.upcoming;
    }

    return BirthdayCountdown(days: days, proximity: proximity);
  }

  @override
  String toString() => 'BirthdayCountdown($days 天, ${proximity.name})';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BirthdayCountdown &&
          other.days == days &&
          other.proximity == proximity);

  @override
  int get hashCode => Object.hash(days, proximity);
}
