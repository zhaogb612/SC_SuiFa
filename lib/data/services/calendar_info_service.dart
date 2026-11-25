/// 日历增强信息：农历、星座、节气、宜忌。
///
/// ═══════════════════════════════════════════════════════════════
///  为什么用 lunar 包而不是接第三方 API
/// ═══════════════════════════════════════════════════════════════
///
/// 用户建议「接入第三方 API」。评估后选择本地库，理由：
///
/// **1. 不用联网**
/// 农历、节气、宜忌都是**确定性的历法计算**，不是实时数据。
/// 接 API 反而意味着：没网就看不了、服务器挂了就空白、
/// 还要处理超时和重试。
///
/// **2. 没有隐私成本**
/// 查黄历要上传日期，虽然是弱隐私，但没必要。
///
/// **3. 没有配额和费用**
///
/// **4. lunar 包覆盖很全**
/// 农历、节气、星座、宜忌、冲煞、五行、值神、九星、彭祖百忌……
/// 比多数免费 API 还完整。
///
/// 唯一取舍：包体积增加约 300 KB。可接受。
///
/// ═══════════════════════════════════════════════════════════════
///  今日运势
/// ═══════════════════════════════════════════════════════════════
///
/// 「运势」是主观内容，没有权威数据源。这里**不编造预测**，
/// 而是展示传统黄历的**客观信息**：宜、忌、冲煞、值神。
///
/// 这些是历法推算的结果，有据可查；
/// 而「今天适合表白」这种结论没有依据，我们不做。
library;

import 'package:lunar/lunar.dart';

/// 某一天的增强日历信息。
class CalendarDayInfo {
  /// 创建信息。
  const CalendarDayInfo({
    required this.solar,
    required this.lunarText,
    required this.lunarDay,
    required this.ganZhiYear,
    required this.ganZhiMonth,
    required this.ganZhiDay,
    required this.zodiac,
    required this.constellation,
    required this.jieQi,
    required this.yi,
    required this.ji,
    required this.chong,
    required this.zhiShen,
    required this.weekdayText,
  });

  /// 公历日期。
  final DateTime solar;

  /// 农历完整描述，如「二〇二五年十月廿二」。
  final String lunarText;

  /// 农历日，如「廿二」。
  final String lunarDay;

  /// 年干支，如「乙巳」。
  final String ganZhiYear;

  /// 月干支。
  final String ganZhiMonth;

  /// 日干支。
  final String ganZhiDay;

  /// 生肖，如「蛇」。
  final String zodiac;

  /// 星座，如「射手座」。
  final String constellation;

  /// 节气（当天不是节气则为空）。
  final String jieQi;

  /// 宜做的事。
  final List<String> yi;

  /// 忌做的事。
  final List<String> ji;

  /// 冲煞，如「冲猪」。
  final String chong;

  /// 值神，如「天德」。
  final String zhiShen;

  /// 星期，如「星期一」。
  final String weekdayText;

  /// 是否今天。
  bool get isToday {
    final now = DateTime.now();
    return solar.year == now.year &&
        solar.month == now.month &&
        solar.day == now.day;
  }
}

/// 日历增强信息服务。
class CalendarInfoService {
  const CalendarInfoService();

  /// 取某天的增强信息。
  CalendarDayInfo infoOf(DateTime date) {
    final solar = Solar.fromYmd(date.year, date.month, date.day);
    final lunar = solar.getLunar();

    // 节气：只有当天的节气才显示
    String jieQi = '';
    try {
      final jq = lunar.getJieQi();
      if (jq.isNotEmpty) jieQi = jq;
    } catch (_) {
      // 部分日期没有节气，忽略
    }

    // 宜忌：lunar 返回空列表表示「诸事不宜」等特殊情况
    List<String> yi = const [];
    List<String> ji = const [];
    try {
      yi = lunar.getDayYi();
      ji = lunar.getDayJi();
    } catch (_) {
      // 忽略
    }

    String chong = '';
    try {
      chong = lunar.getDayChongDesc();
    } catch (_) {
      // 忽略
    }

    String zhiShen = '';
    try {
      zhiShen = lunar.getZhiXing();
    } catch (_) {
      // 忽略
    }

    return CalendarDayInfo(
      solar: date,
      lunarText: lunar.toString(),
      lunarDay: lunar.getDayInChinese(),
      ganZhiYear: lunar.getYearInGanZhi(),
      ganZhiMonth: lunar.getMonthInGanZhi(),
      ganZhiDay: lunar.getDayInGanZhi(),
      zodiac: lunar.getYearShengXiao(),
      constellation: _constellation(date),
      jieQi: jieQi,
      yi: yi,
      ji: ji,
      chong: chong,
      zhiShen: zhiShen,
      weekdayText: _weekday(date),
    );
  }

  /// 农历日的简短标签，用于日历格子。
  ///
  /// 优先显示节气，其次农历初一显示月份，其他显示农历日。
  String shortLabel(DateTime date) {
    try {
      final solar = Solar.fromYmd(date.year, date.month, date.day);
      final lunar = solar.getLunar();

      final jq = lunar.getJieQi();
      if (jq.isNotEmpty) return jq;

      final day = lunar.getDayInChinese();
      if (day == '初一') {
        final month = lunar.getMonthInChinese();
        return '$month月';
      }
      return day;
    } catch (_) {
      return '';
    }
  }

  /// 星座。
  ///
  /// 用日期区间判断，不依赖库——规则简单且确定。
  static String _constellation(DateTime date) {
    final m = date.month;
    final d = date.day;

    // 每个星座的起始日
    const names = [
      '摩羯座', '水瓶座', '双鱼座', '白羊座', '金牛座', '双子座',
      '巨蟹座', '狮子座', '处女座', '天秤座', '天蝎座', '射手座',
    ];
    // 起始日（按月份 1-12）
    const starts = [20, 19, 21, 20, 21, 22, 23, 23, 23, 24, 23, 22];

    // 如果日期小于本月起始日，属于上一个星座
    final index = d < starts[m - 1] ? (m - 2 + 12) % 12 : m - 1;
    return names[index];
  }

  static String _weekday(DateTime date) {
    const names = [
      '星期一', '星期二', '星期三', '星期四',
      '星期五', '星期六', '星期日',
    ];
    return names[date.weekday - 1];
  }
}
