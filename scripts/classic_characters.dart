/// 经典角色清单。
///
/// ═══════════════════════════════════════════════════════════════
///  为什么需要手动挑选
/// ═══════════════════════════════════════════════════════════════
///
/// 按「热门作品」抓取能覆盖当前流行番剧，但会漏掉两类：
/// 1. **年代久远的经典**（EVA、攻壳、星际牛仔等）
///    它们的作品热度已过峰值，不在 POPULARITY 前列
/// 2. **配角/高人气非主角**（如利威尔的队友、剧场版角色）
///
/// 因此额外维护一份经典角色清单，抓取时按名字定向查询补入。
///
/// ═══════════════════════════════════════════════════════════════
///  注意：这里用罗马音
/// ═══════════════════════════════════════════════════════════════
///
/// AniList 的 search 只认罗马音/英文（P0 实测确认），
/// 所以清单里写 `Rei Ayanami` 而不是「绫波丽」。
library;

/// 一个待定向抓取的经典角色。
class ClassicCharacter {
  /// 创建条目。
  const ClassicCharacter({
    required this.query,
    required this.work,
  });

  /// 检索用的罗马音名。
  final String query;

  /// 所属作品（仅用于日志，不参与请求）。
  final String work;
}

/// 经典角色清单。
///
/// 挑选标准：跨越 1990s–2010s，覆盖机甲/日常/奇幻/科幻等主要类型，
/// 且角色本身在中文与日文圈都有较高认知度。
const List<ClassicCharacter> kClassicCharacters = [
  // ── 1990s 经典 ───────────────────────────────────────────
  ClassicCharacter(query: 'Rei Ayanami', work: '新世纪福音战士'),
  ClassicCharacter(query: 'Asuka Langley Soryu', work: '新世纪福音战士'),
  ClassicCharacter(query: 'Shinji Ikari', work: '新世纪福音战士'),
  ClassicCharacter(query: 'Spike Spiegel', work: '星际牛仔'),
  ClassicCharacter(query: 'Faye Valentine', work: '星际牛仔'),
  ClassicCharacter(query: 'Motoko Kusanagi', work: '攻壳机动队'),
  ClassicCharacter(query: 'Sailor Moon', work: '美少女战士'),
  ClassicCharacter(query: 'Sakura Kinomoto', work: '魔卡少女樱'),
  ClassicCharacter(query: 'Ranma Saotome', work: '乱马1/2'),
  ClassicCharacter(query: 'Lum', work: '福星小子'),

  // ── 2000s 经典 ───────────────────────────────────────────
  ClassicCharacter(query: 'Naruto Uzumaki', work: '火影忍者'),
  ClassicCharacter(query: 'Sasuke Uchiha', work: '火影忍者'),
  ClassicCharacter(query: 'Sakura Haruno', work: '火影忍者'),
  ClassicCharacter(query: 'Kakashi Hatake', work: '火影忍者'),
  ClassicCharacter(query: 'Monkey D. Luffy', work: '海贼王'),
  ClassicCharacter(query: 'Roronoa Zoro', work: '海贼王'),
  ClassicCharacter(query: 'Nami', work: '海贼王'),
  ClassicCharacter(query: 'Ichigo Kurosaki', work: '死神'),
  ClassicCharacter(query: 'Rukia Kuchiki', work: '死神'),
  ClassicCharacter(query: 'Edward Elric', work: '钢之炼金术师'),
  ClassicCharacter(query: 'Alphonse Elric', work: '钢之炼金术师'),
  ClassicCharacter(query: 'Roy Mustang', work: '钢之炼金术师'),
  ClassicCharacter(query: 'Gintoki Sakata', work: '银魂'),
  ClassicCharacter(query: 'Kagura', work: '银魂'),
  ClassicCharacter(query: 'Light Yagami', work: '死亡笔记'),
  ClassicCharacter(query: 'L Lawliet', work: '死亡笔记'),
  ClassicCharacter(query: 'Misa Amane', work: '死亡笔记'),
  ClassicCharacter(query: 'Haruhi Suzumiya', work: '凉宫春日的忧郁'),
  ClassicCharacter(query: 'Yuki Nagato', work: '凉宫春日的忧郁'),
  ClassicCharacter(query: 'Mikuru Asahina', work: '凉宫春日的忧郁'),
  ClassicCharacter(query: 'Saber', work: 'Fate/stay night'),
  ClassicCharacter(query: 'Rin Tohsaka', work: 'Fate/stay night'),
  ClassicCharacter(query: 'Sakura Matou', work: 'Fate/stay night'),
  ClassicCharacter(query: 'Shana', work: '灼眼的夏娜'),
  ClassicCharacter(query: 'Louise Valliere', work: '零之使魔'),

  // ── 2010s 经典 ───────────────────────────────────────────
  ClassicCharacter(query: 'Kirito', work: '刀剑神域'),
  ClassicCharacter(query: 'Asuna Yuuki', work: '刀剑神域'),
  ClassicCharacter(query: 'Levi Ackerman', work: '进击的巨人'),
  ClassicCharacter(query: 'Eren Yeager', work: '进击的巨人'),
  ClassicCharacter(query: 'Mikasa Ackerman', work: '进击的巨人'),
  ClassicCharacter(query: 'Goku', work: '龙珠'),
  ClassicCharacter(query: 'Vegeta', work: '龙珠'),
  ClassicCharacter(query: 'Bulma', work: '龙珠'),
  ClassicCharacter(query: 'Saitama', work: '一拳超人'),
  ClassicCharacter(query: 'Genos', work: '一拳超人'),
  ClassicCharacter(query: 'Rem', work: 'Re:从零开始的异世界生活'),
  ClassicCharacter(query: 'Ram', work: 'Re:从零开始的异世界生活'),
  ClassicCharacter(query: 'Emilia', work: 'Re:从零开始的异世界生活'),
  ClassicCharacter(query: 'Megumin', work: '为美好的世界献上祝福'),
  ClassicCharacter(query: 'Aqua', work: '为美好的世界献上祝福'),
  ClassicCharacter(query: 'Darkness', work: '为美好的世界献上祝福'),
  ClassicCharacter(query: 'Hatsune Miku', work: 'VOCALOID'),
  ClassicCharacter(query: 'Gojou Satoru', work: '咒术回战'),
  ClassicCharacter(query: 'Itadori Yuuji', work: '咒术回战'),
  ClassicCharacter(query: 'Nezuko Kamado', work: '鬼灭之刃'),
  ClassicCharacter(query: 'Tanjiro Kamado', work: '鬼灭之刃'),
  ClassicCharacter(query: 'Zenitsu Agatsuma', work: '鬼灭之刃'),
  ClassicCharacter(query: 'Inosuke Hashibira', work: '鬼灭之刃'),

  // ── 日常 / 治愈系 ────────────────────────────────────────
  ClassicCharacter(query: 'Violet Evergarden', work: '紫罗兰永恒花园'),
  ClassicCharacter(query: 'Kousei Arima', work: '四月是你的谎言'),
  ClassicCharacter(query: 'Kaori Miyazono', work: '四月是你的谎言'),
  ClassicCharacter(query: 'Rikka Takanashi', work: '中二病也要谈恋爱'),
  ClassicCharacter(query: 'Chitoge Kirisaki', work: '伪恋'),
  ClassicCharacter(query: 'Kosaki Onodera', work: '伪恋'),
  ClassicCharacter(query: 'Yui Hirasawa', work: '轻音少女'),
  ClassicCharacter(query: 'Mio Akiyama', work: '轻音少女'),
  ClassicCharacter(query: 'Azusa Nakano', work: '轻音少女'),
  ClassicCharacter(query: 'Madoka Kaname', work: '魔法少女小圆'),
  ClassicCharacter(query: 'Homura Akemi', work: '魔法少女小圆'),
  ClassicCharacter(query: 'Mami Tomoe', work: '魔法少女小圆'),

  // ── 科幻 / 机甲 ──────────────────────────────────────────
  ClassicCharacter(query: 'Amuro Ray', work: '机动战士高达'),
  ClassicCharacter(query: 'Char Aznable', work: '机动战士高达'),
  ClassicCharacter(query: 'Setsuna F. Seiei', work: '机动战士高达00'),
  ClassicCharacter(query: 'Simon', work: '天元突破'),
  ClassicCharacter(query: 'Yoko Littner', work: '天元突破'),
  ClassicCharacter(query: 'Lelouch Lamperouge', work: '叛逆的鲁路修'),
  ClassicCharacter(query: 'C.C.', work: '叛逆的鲁路修'),
  ClassicCharacter(query: 'Kallen Stadtfeld', work: '叛逆的鲁路修'),
  ClassicCharacter(query: 'Suzaku Kururugi', work: '叛逆的鲁路修'),

  // ── 运动 / 竞技 ──────────────────────────────────────────
  ClassicCharacter(query: 'Hinata Shouyou', work: '排球少年'),
  ClassicCharacter(query: 'Kageyama Tobio', work: '排球少年'),
  ClassicCharacter(query: 'Kuroko Tetsuya', work: '黑子的篮球'),
  ClassicCharacter(query: 'Kagami Taiga', work: '黑子的篮球'),
  ClassicCharacter(query: 'Eijun Sawamura', work: '钻石王牌'),

  // ── 其他高认知度 ─────────────────────────────────────────
  ClassicCharacter(query: 'Conan Edogawa', work: '名侦探柯南'),
  ClassicCharacter(query: 'Ran Mouri', work: '名侦探柯南'),
  ClassicCharacter(query: 'Shinichi Kudo', work: '名侦探柯南'),
  ClassicCharacter(query: 'Ai Haibara', work: '名侦探柯南'),
  ClassicCharacter(query: 'Doraemon', work: '哆啦A梦'),
  ClassicCharacter(query: 'Nobita Nobi', work: '哆啦A梦'),
  ClassicCharacter(query: 'Totoro', work: '龙猫'),
  ClassicCharacter(query: 'Chihiro Ogino', work: '千与千寻'),
  ClassicCharacter(query: 'Howl', work: '哈尔的移动城堡'),
  ClassicCharacter(query: 'Ashitaka', work: '幽灵公主'),
  ClassicCharacter(query: 'San', work: '幽灵公主'),
  ClassicCharacter(query: 'Kiki', work: '魔女宅急便'),
  ClassicCharacter(query: 'Pikachu', work: '精灵宝可梦'),
  ClassicCharacter(query: 'Ash Ketchum', work: '精灵宝可梦'),
  ClassicCharacter(query: 'Yugi Muto', work: '游戏王'),
  ClassicCharacter(query: 'Kenshin Himura', work: '浪客剑心'),
  ClassicCharacter(query: 'Inuyasha', work: '犬夜叉'),
  ClassicCharacter(query: 'Kagome Higurashi', work: '犬夜叉'),
  ClassicCharacter(query: 'Sesshomaru', work: '犬夜叉'),
  ClassicCharacter(query: 'Lina Inverse', work: '秀逗魔导士'),
];
