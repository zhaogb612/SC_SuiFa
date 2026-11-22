/// 生日日期计算工具。
///
/// 本文件是**纯 Dart**，不依赖 Flutter，因此可脱离 UI 环境快速单元测试。
/// 这是项目中唯一允许实现生日天数计算的地方，UI 层不得自行计算。
///
/// 需要覆盖的边界条件见 `docs/05-提醒系统.md` §5。
library;

/// 生日日期计算器。
///
/// 所有方法均以「月、日」为输入，年份仅用于确定具体日期。
/// 生日按**年度循环**处理：角色的出生年份不参与计算。
abstract final class BirthdayCalculator {
  /// 判断是否为闰年。
  ///
  /// 规则：能被 4 整除但不能被 100 整除，或能被 400 整除。
  static bool isLeapYear(int year) {
    if (year % 400 == 0) return true;
    if (year % 100 == 0) return false;
    return year % 4 == 0;
  }

  /// 解析「月-日」在指定年份对应的真实日期。
  ///
  /// 特殊处理 2 月 29 日：在平年回退到 **2 月 28 日**。
  ///
  /// 选择 2/28 而非 3/1 的理由：大多数人直觉上「生日在 2 月底」，
  /// 提前一天更符合心理预期；且若按 3/1 会与真正 3 月 1 日生日撞车。
  ///
  /// 若传入的月日本身非法（如 13 月 40 日），会抛出 [ArgumentError]。
  static DateTime resolveBirthday(int year, int month, int day) {
    if (month < 1 || month > 12) {
      throw ArgumentError.value(month, 'month', '月份必须在 1-12 之间');
    }
    if (day < 1 || day > 31) {
      throw ArgumentError.value(day, 'day', '日期必须在 1-31 之间');
    }

    // 2 月 29 日在平年回退
    if (month == 2 && day == 29 && !isLeapYear(year)) {
      return DateTime(year, 2, 28);
    }

    // 校验该月是否真的有这一天（如 4 月 31 日）
    final result = DateTime(year, month, day);
    if (result.month != month || result.day != day) {
      throw ArgumentError('$year 年 $month 月没有 $day 日');
    }
    return result;
  }

  /// 计算距离下一次生日还有多少天。
  ///
  /// 返回值语义：
  /// - `0`：今天就是生日
  /// - `1`：明天
  /// - `N`：还有 N 天
  ///
  /// 跨年时正确返回正数（如 12/30 查 1/2 返回 3，而非 -362）。
  ///
  /// [now] 仅供测试注入，生产代码不应传入。
  static int daysUntil({
    required int month,
    required int day,
    DateTime? now,
  }) {
    final today = dateOnly(now ?? DateTime.now());
    var target = resolveBirthday(today.year, month, day);

    // 今年的生日已过，则看明年
    if (target.isBefore(today)) {
      target = resolveBirthday(today.year + 1, month, day);
    }

    return target.difference(today).inDays;
  }

  /// 计算从指定日期起，下一次生日的完整日期。
  ///
  /// 与 [daysUntil] 使用同一套逻辑，但返回 [DateTime]。
  static DateTime nextBirthday({
    required int month,
    required int day,
    DateTime? now,
  }) {
    final today = dateOnly(now ?? DateTime.now());
    var target = resolveBirthday(today.year, month, day);

    if (target.isBefore(today)) {
      target = resolveBirthday(today.year + 1, month, day);
    }

    return target;
  }

  /// 判断今天是否是生日。
  static bool isToday({
    required int month,
    required int day,
    DateTime? now,
  }) {
    return daysUntil(month: month, day: day, now: now) == 0;
  }

  /// 计算某人在指定年份的**周岁**。
  ///
  /// 若出生年份未知（动漫角色常见），返回 `null`。
  static int? ageInYear({
    required int birthYear,
    required int birthMonth,
    required int birthDay,
    DateTime? now,
  }) {
    final today = dateOnly(now ?? DateTime.now());
    var age = today.year - birthYear;

    // 今年的生日还没到，减一岁
    final thisYearBirthday = resolveBirthday(today.year, birthMonth, birthDay);
    if (thisYearBirthday.isAfter(today)) {
      age -= 1;
    }
    return age;
  }

  /// 剥离时间部分，只保留日期。
  ///
  /// 所有天数计算都必须先归一化到零点，否则「今天 14:00 查生日」
  /// 会因为时间差而少算一天。
  static DateTime dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);
  /// 计算下次生日时的年龄（「将满多少岁」）。
  ///
  /// [birthYear] 为 null 时返回 null。
  static int? ageAtNextBirthday({
    int? birthYear,
    required int birthMonth,
    required int birthDay,
    DateTime? now,
  }) {
    if (birthYear == null) return null;
    return ageInYear(
          birthYear: birthYear,
          birthMonth: birthMonth,
          birthDay: birthDay,
          now: now,
        )! +
        1;
  }

  /// 计算上次生日时的年龄。
  ///
  /// 用于「已过生日」分组，显示「刚过 28 岁生日」。
  static int? ageAtLastBirthday({
    int? birthYear,
    required int birthMonth,
    required int birthDay,
    DateTime? now,
  }) {
    if (birthYear == null) return null;

    final today = dateOnly(now ?? DateTime.now());
    final thisYearBirthday = resolveBirthday(today.year, birthMonth, birthDay);

    if (!thisYearBirthday.isAfter(today)) {
      return today.year - birthYear;
    }
    return today.year - birthYear - 1;
  }

  /// 计算距离上次生日过了多少天。
  ///
  /// 用于「已过」分组。今天就是生日时返回 0。
  static int daysSince({
    required int month,
    required int day,
    DateTime? now,
  }) {
    final today = dateOnly(now ?? DateTime.now());
    var last = resolveBirthday(today.year, month, day);

    if (last.isAfter(today)) {
      last = resolveBirthday(today.year - 1, month, day);
    }

    return today.difference(last).inDays;
  }

  /// 根据月日推导星座名称（中文）。
  /// 到下一个星座起始日的前一天结束。
  ///
  /// 边界表（月 → 该月内星座切换的分界日）：
  /// - 1/20 水瓶、2/19 双鱼、3/21 白羊、4/20 金牛
  /// - 5/21 双子、6/22 巨蟹、7/23 狮子、8/23 处女
  /// - 9/23 天秤、10/24 天蝎、11/23 射手、12/22 摩羯
  ///
  /// 因此：在某月的分界日**之前**，属于上一个月开始的那个星座。
  /// 例如 2 月 2 日在 2/19 之前，属于 1/20 开始的水瓶座。
  static String zodiacSign(int month, int day) {
    if (month < 1 || month > 12) {
      throw ArgumentError.value(month, 'month', '月份必须在 1-12 之间');
    }

    // 每个月的星座分界日（1-based 月份索引）
    const boundaries = <int, int>{
      1: 20,
      2: 19,
      3: 21,
      4: 20,
      5: 21,
      6: 22,
      7: 23,
      8: 23,
      9: 23,
      10: 24,
      11: 23,
      12: 22,
    };

    // 每个分界日之后开始的星座（按月份索引）
    const signsAfterBoundary = <int, String>{
      1: '水瓶座',
      2: '双鱼座',
      3: '白羊座',
      4: '金牛座',
      5: '双子座',
      6: '巨蟹座',
      7: '狮子座',
      8: '处女座',
      9: '天秤座',
      10: '天蝎座',
      11: '射手座',
      12: '摩羯座',
    };

    final boundary = boundaries[month]!;

    if (day >= boundary) {
      // 已过本月的分界日 → 本月开始的星座
      return signsAfterBoundary[month]!;
    }

    // 未到分界日 → 上一个月开始的星座（1 月回绕到 12 月）
    final prevMonth = month == 1 ? 12 : month - 1;
    return signsAfterBoundary[prevMonth]!;
  }
}
