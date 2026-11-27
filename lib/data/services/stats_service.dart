/// 数据统计：把散落各处的记录汇总成可读的数字。
///
/// ═══════════════════════════════════════════════════════════════
///  设计
/// ═══════════════════════════════════════════════════════════════
///
/// 纯函数，不碰 UI 也不碰数据库。
/// 输入是已有的领域模型列表，输出是统计结果对象。
///
/// 这样可以：
/// · 单独写单元测试（不需要 Widget 环境）
/// · 在多个页面复用（首页摘要、独立统计页）
/// · 将来要加图表，计算逻辑不用动
library;

import '../../domain/models/diary_entry.dart';
import '../../domain/models/memo.dart';
import '../../domain/models/person.dart';

/// 一个月的人数分布。
class MonthBucket {
  /// 创建分组。
  const MonthBucket({required this.month, required this.count});

  /// 月份（1–12）。
  final int month;

  /// 该月生日人数。
  final int count;

  /// 中文月份标签。
  String get label => '$month 月';
}

/// 生日统计结果。
class BirthdayStats {
  /// 创建统计结果。
  const BirthdayStats({
    required this.total,
    required this.animeCount,
    required this.realCount,
    required this.unknownKindCount,
    required this.withYear,
    required this.withoutYear,
    required this.favoriteCount,
    required this.withAvatar,
    required this.byMonth,
    required this.distinctDays,
    required this.mostCrowdedDay,
    required this.mostCrowdedCount,
    required this.avgAge,
    required this.zodiacCounts,
  });

  /// 总人数。
  final int total;

  /// 动漫角色数。
  final int animeCount;

  /// 身边人数。
  final int realCount;

  /// 类型未知（历史数据）。
  final int unknownKindCount;

  /// 填了出生年份的数量。
  final int withYear;

  /// 没填出生年份的数量。
  final int withoutYear;

  /// 收藏数量。
  final int favoriteCount;

  /// 有头像的数量。
  final int withAvatar;

  /// 按月份的分布（只含有人数的月份，按月份升序）。
  final List<MonthBucket> byMonth;

  /// 有生日的不同「月-日」组合数量。
  final int distinctDays;

  /// 人数最多的那天（月-日），如「3 月 24 日」；无人时为空。
  final String mostCrowdedDay;

  /// 那天有几个。
  final int mostCrowdedCount;

  /// 平均年龄（只统计填了年份且年龄合理的）。
  final double? avgAge;

  /// 星座分布（星座名 → 人数）。
  final Map<String, int> zodiacCounts;

  /// 人数最多的月份。
  MonthBucket? get peakMonth {
    if (byMonth.isEmpty) return null;
    return byMonth.reduce((a, b) => b.count > a.count ? b : a);
  }

  /// 是否有任何数据。
  bool get isEmpty => total == 0;
}

/// 日记统计结果。
class DiaryStats {
  /// 创建统计结果。
  const DiaryStats({
    required this.total,
    required this.thisMonth,
    required this.thisYear,
    required this.totalChars,
    required this.longestChars,
    required this.activeDays,
    required this.currentStreak,
    required this.longestStreak,
    required this.moodCounts,
    required this.firstEntry,
    required this.lastEntry,
    required this.byMonthThisYear,
  });

  /// 总篇数。
  final int total;

  /// 本月篇数。
  final int thisMonth;

  /// 今年篇数。
  final int thisYear;

  /// 总字数。
  final int totalChars;

  /// 最长一篇的字数。
  final int longestChars;

  /// 写日记的不同天数。
  final int activeDays;

  /// 当前连续写作天数。
  final int currentStreak;

  /// 历史最长连续天数。
  final int longestStreak;

  /// 心情分布。
  final Map<DiaryMood, int> moodCounts;

  /// 第一篇的日期。
  final DateTime? firstEntry;

  /// 最后一篇的日期。
  final DateTime? lastEntry;

  /// 今年每月的篇数（索引 0 对应 1 月）。
  final List<int> byMonthThisYear;

  /// 是否有任何数据。
  bool get isEmpty => total == 0;

  /// 平均每篇字数。
  int get avgChars => total == 0 ? 0 : (totalChars / total).round();
}

/// 备忘录统计结果。
class MemoStats {
  /// 创建统计结果。
  const MemoStats({
    required this.total,
    required this.done,
    required this.pending,
    required this.pinned,
    required this.withReminder,
    required this.overdue,
    required this.doneThisWeek,
  });

  /// 总数。
  final int total;

  /// 已完成。
  final int done;

  /// 待办。
  final int pending;

  /// 置顶。
  final int pinned;

  /// 有提醒。
  final int withReminder;

  /// 已过期未完成。
  final int overdue;

  /// 本周完成数。
  final int doneThisWeek;

  /// 完成率（0–1）。
  double get doneRate => total == 0 ? 0 : done / total;

  /// 是否有任何数据。
  bool get isEmpty => total == 0;
}

/// 统计服务。
class StatsService {
  const StatsService();

  /// 计算生日统计。
  BirthdayStats computeBirthday(List<Person> persons) {
    if (persons.isEmpty) {
      return const BirthdayStats(
        total: 0,
        animeCount: 0,
        realCount: 0,
        unknownKindCount: 0,
        withYear: 0,
        withoutYear: 0,
        favoriteCount: 0,
        withAvatar: 0,
        byMonth: [],
        distinctDays: 0,
        mostCrowdedDay: '',
        mostCrowdedCount: 0,
        avgAge: null,
        zodiacCounts: {},
      );
    }

    var anime = 0;
    var real = 0;
    var unknown = 0;
    var withYear = 0;
    var favorite = 0;
    var withAvatar = 0;

    // 月份计数
    final monthCounts = List<int>.filled(13, 0);
    // 「月-日」去重
    final daySet = <String>{};
    final dayCounts = <String, int>{};
    final zodiacCounts = <String, int>{};
    final ages = <int>[];
    final now = DateTime.now();

    for (final p in persons) {
      // 类型
      switch (p.kind) {
        case PersonKind.anime:
          anime++;
        case PersonKind.real:
          real++;
      }

      // 年份
      final year = p.birthYear;
      if (year != null && year > 0) {
        withYear++;
        final age = _ageOf(year, p.birthMonth, p.birthDay, now);
        // 过滤明显的错误数据（未来年份或超大年龄）
        if (age > 0 && age < 130) ages.add(age);
      }

      if (p.isFavorite) favorite++;
      if ((p.avatarPath?.isNotEmpty ?? false) ||
          (p.avatarUrl?.isNotEmpty ?? false)) {
        withAvatar++;
      }

      // 月份
      if (p.birthMonth >= 1 && p.birthMonth <= 12) {
        monthCounts[p.birthMonth]++;
      }

      // 月-日
      if (p.birthMonth >= 1 &&
          p.birthMonth <= 12 &&
          p.birthDay >= 1 &&
          p.birthDay <= 31) {
        final key = '${p.birthMonth}-${p.birthDay}';
        daySet.add(key);
        dayCounts[key] = (dayCounts[key] ?? 0) + 1;
      }

      // 星座
      if (p.birthMonth >= 1 && p.birthMonth <= 12 && p.birthDay >= 1) {
        final z = zodiacOf(p.birthMonth, p.birthDay);
        zodiacCounts[z] = (zodiacCounts[z] ?? 0) + 1;
      }
    }

    // 按月份整理（只保留有人的）
    final byMonth = <MonthBucket>[];
    for (var m = 1; m <= 12; m++) {
      if (monthCounts[m] > 0) {
        byMonth.add(MonthBucket(month: m, count: monthCounts[m]));
      }
    }

    // 最拥挤的一天
    var crowdedKey = '';
    var crowdedCount = 0;
    for (final e in dayCounts.entries) {
      if (e.value > crowdedCount) {
        crowdedKey = e.key;
        crowdedCount = e.value;
      }
    }
    var crowdedLabel = '';
    if (crowdedKey.isNotEmpty) {
      final parts = crowdedKey.split('-');
      crowdedLabel = '${parts[0]} 月 ${parts[1]} 日';
    }

    return BirthdayStats(
      total: persons.length,
      animeCount: anime,
      realCount: real,
      unknownKindCount: unknown,
      withYear: withYear,
      withoutYear: persons.length - withYear,
      favoriteCount: favorite,
      withAvatar: withAvatar,
      byMonth: byMonth,
      distinctDays: daySet.length,
      mostCrowdedDay: crowdedLabel,
      mostCrowdedCount: crowdedCount,
      avgAge: ages.isEmpty
          ? null
          : ages.reduce((a, b) => a + b) / ages.length,
      zodiacCounts: zodiacCounts,
    );
  }

  /// 计算日记统计。
  DiaryStats computeDiary(List<DiaryEntry> entries, {DateTime? now}) {
    final today = now ?? DateTime.now();

    if (entries.isEmpty) {
      return DiaryStats(
        total: 0,
        thisMonth: 0,
        thisYear: 0,
        totalChars: 0,
        longestChars: 0,
        activeDays: 0,
        currentStreak: 0,
        longestStreak: 0,
        moodCounts: const {},
        firstEntry: null,
        lastEntry: null,
        byMonthThisYear: List<int>.filled(12, 0),
      );
    }

    // 按日期排序（旧 → 新）
    final sorted = [...entries]..sort(
        (a, b) => a.entryDate.compareTo(b.entryDate),
      );

    var thisMonth = 0;
    var thisYear = 0;
    var totalChars = 0;
    var longest = 0;
    final activeDates = <String>{};
    final moodCounts = <DiaryMood, int>{};
    final monthly = List<int>.filled(12, 0);

    for (final e in sorted) {
      final d = e.entryDate;
      final chars = e.content.length;
      totalChars += chars;
      if (chars > longest) longest = chars;

      if (d.year == today.year && d.month == today.month) thisMonth++;
      if (d.year == today.year) {
        thisYear++;
        if (d.month >= 1 && d.month <= 12) {
          monthly[d.month - 1]++;
        }
      }

      activeDates.add(_dateKey(d));
      if (e.mood != null) {
        moodCounts[e.mood!] = (moodCounts[e.mood!] ?? 0) + 1;
      }
    }

    return DiaryStats(
      total: sorted.length,
      thisMonth: thisMonth,
      thisYear: thisYear,
      totalChars: totalChars,
      longestChars: longest,
      activeDays: activeDates.length,
      currentStreak: _currentStreak(activeDates, today),
      longestStreak: _longestStreak(activeDates),
      moodCounts: moodCounts,
      firstEntry: sorted.first.entryDate,
      lastEntry: sorted.last.entryDate,
      byMonthThisYear: monthly,
    );
  }

  /// 计算备忘录统计。
  MemoStats computeMemo(List<Memo> memos, {DateTime? now}) {
    final today = now ?? DateTime.now();

    if (memos.isEmpty) {
      return const MemoStats(
        total: 0,
        done: 0,
        pending: 0,
        pinned: 0,
        withReminder: 0,
        overdue: 0,
        doneThisWeek: 0,
      );
    }

    var done = 0;
    var pinned = 0;
    var withReminder = 0;
    var overdue = 0;
    var doneThisWeek = 0;

    // 本周起点（周一）
    final weekStart = DateTime(
      today.year,
      today.month,
      today.day - (today.weekday - 1),
    );

    for (final m in memos) {
      if (m.isDone) {
        done++;
        // updatedAt 近似当作完成时间
        if (!m.updatedAt.isBefore(weekStart)) doneThisWeek++;
      }
      if (m.isPinned) pinned++;
      if (m.remindAt != null) withReminder++;
      if (m.isOverdue) overdue++;
    }

    return MemoStats(
      total: memos.length,
      done: done,
      pending: memos.length - done,
      pinned: pinned,
      withReminder: withReminder,
      overdue: overdue,
      doneThisWeek: doneThisWeek,
    );
  }

  // ═══════════════════════════════════════════════════════════
  //  工具
  // ═══════════════════════════════════════════════════════════

  /// 星座（按日期区间）。
  ///
  /// ═══════════════════════════════════════════════════════
  ///  索引关系（这里曾是 bug 来源）
  /// ═══════════════════════════════════════════════════════
  ///
  /// 星座与月份**错一位**对应：
  ///   1 月跨 摩羯(12/22-1/19) + 水瓶(1/20-)
  ///   3 月跨 双鱼(2/19-3/20) + 白羊(3/21-)
  ///
  /// 所以：
  ///   day < 本月起始日 → 属于「上一个月开始」的星座 = names[month-1]
  ///   day >= 起始日    → 属于「本月开始」的星座   = names[month]
  ///
  /// 之前写成 `(month-2+12)%12`，把 3/20 算成了水瓶座（应为双鱼座）。
  /// 单元测试抓到了这个错误。
  static String zodiacOf(int month, int day) {
    if (month < 1 || month > 12) return '';

    // 索引 0 = 摩羯（12 月下旬开始），1 = 水瓶，…，11 = 射手
    const names = [
      '摩羯座', '水瓶座', '双鱼座', '白羊座', '金牛座', '双子座',
      '巨蟹座', '狮子座', '处女座', '天秤座', '天蝎座', '射手座',
    ];
    // 各月「星座切换日」：1/20 水瓶开始，2/19 双鱼开始…
    const starts = [20, 19, 21, 20, 21, 22, 23, 23, 23, 24, 23, 22];

    // day 早于切换日 → 仍是上个月开始的那个星座
    // 例：3/20 < 21 → names[2] = 双鱼座 ✓
    //     3/21 >= 21 → names[3] = 白羊座 ✓
    final idx = day < starts[month - 1] ? month - 1 : month % 12;
    return names[idx];
  }

  static int _ageOf(int year, int month, int day, DateTime now) {
    var age = now.year - year;
    final birthdayThisYear = DateTime(now.year, month, day);
    final today = DateTime(now.year, now.month, now.day);
    if (birthdayThisYear.isAfter(today)) age -= 1;
    return age;
  }

  static String _dateKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  /// 当前连续天数（含今天或昨天起始）。
  static int _currentStreak(Set<String> dates, DateTime today) {
    if (dates.isEmpty) return 0;

    var cursor = DateTime(today.year, today.month, today.day);
    // 今天没写不算断——从昨天开始算
    if (!dates.contains(_dateKey(cursor))) {
      cursor = cursor.subtract(const Duration(days: 1));
      if (!dates.contains(_dateKey(cursor))) return 0;
    }

    var streak = 0;
    while (dates.contains(_dateKey(cursor))) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  /// 历史最长连续天数。
  static int _longestStreak(Set<String> dates) {
    if (dates.isEmpty) return 0;

    final sorted = dates.toList()..sort();
    var longest = 1;
    var current = 1;

    for (var i = 1; i < sorted.length; i++) {
      final prev = DateTime.parse(sorted[i - 1]);
      final curr = DateTime.parse(sorted[i]);
      final diff = curr.difference(prev).inDays;

      if (diff == 1) {
        current++;
        if (current > longest) longest = current;
      } else if (diff > 1) {
        current = 1;
      }
    }
    return longest;
  }
}
