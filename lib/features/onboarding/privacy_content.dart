/// 隐私政策内容。
///
/// 双版本：
/// · 简明版：大白话，让用户真正看懂（默认展示）
/// · 完整版：九章正式条款，满足应用商店合规要求
///
/// 为什么两个都要：大多数应用的通病是只给一份看不懂的法律文本，
/// 用户点「同意」时并不知道自己同意了什么。简明版解决这个问题，
/// 完整版满足审核。
library;

/// 简明版要点。
class BriefPoint {
  /// 创建要点。
  const BriefPoint({required this.title, required this.body});

  /// 要点标题。
  final String title;

  /// 说明。
  final String body;
}

/// 简明版内容。
const List<BriefPoint> kBriefPoints = [
  BriefPoint(
    title: '我们不收集你的任何信息',
    body: '没有账号，不用注册登录。不收集姓名、手机号、'
        '设备标识符或位置。',
  ),
  BriefPoint(
    title: '你的数据只存在这台手机里',
    body: '生日、提醒、日记全部保存在本地。'
        '我们没有服务器，你的数据不会离开这台设备。',
  ),
  BriefPoint(
    title: '只有两件事会联网',
    body: '你搜索的角色本地没有时，会向 AniList 查询；'
        '你主动点「检查更新」时，会向 GitHub 查询。\n'
        '这两次请求都不包含任何能识别你身份的信息。',
  ),
  BriefPoint(
    title: '加密日记的密码只有你知道',
    body: '密码不保存在任何地方，我们无法帮你找回。'
        '忘记密码意味着那些日记永久打不开。',
  ),
  BriefPoint(
    title: '你可以随时删除所有数据',
    body: '设置里能清空数据，卸载应用会一并删除。'
        '也能随时导出备份带走。',
  ),
];

/// 完整版的一章。
class PolicySection {
  /// 创建章节。
  const PolicySection({
    required this.number,
    required this.title,
    required this.paragraphs,
  });

  /// 章节编号（如「一」）。
  final String number;

  /// 章节标题。
  final String title;

  /// 段落列表。
  final List<String> paragraphs;
}

/// 政策版本与生效日期。
const String kPolicyVersion = '1.0';
const String kPolicyUpdatedAt = '2026 年 11 月 22 日';
const String kPolicyEffectiveAt = '2026 年 11 月 22 日';

/// 运营者信息（开源项目，用仓库代替公司主体）。
const String kOperatorName = '岁笺 开源项目';
const String kOperatorContact = 'GitHub Issues';

/// 完整版九章。
const List<PolicySection> kFullPolicy = [
  PolicySection(
    number: '一',
    title: '引言',
    paragraphs: [
      '岁笺（以下简称「本应用」）是一款记录动漫角色与身边人生日、'
          '并提供日记功能的本地应用。',
      '本政策说明本应用如何处理你的信息。'
          '请在使用前仔细阅读，特别是加粗标注的部分。',
      '本应用由 $kOperatorName 开发与维护。'
          '如有疑问，可通过 $kOperatorContact 与我们联系。',
    ],
  ),
  PolicySection(
    number: '二',
    title: '我们收集哪些信息',
    paragraphs: [
      '**本应用不收集任何个人身份信息。**',
      '具体而言，我们不收集：',
      '· 姓名、手机号、电子邮箱等联系信息\n'
          '· 设备标识符（IMEI、Android ID、MAC 地址等）\n'
          '· 地理位置信息\n'
          '· 通讯录、短信、通话记录\n'
          '· 应用使用行为与统计',
      '你主动录入的内容（人物姓名、生日、备注、日记正文）'
          '仅保存在本机，不会上传到任何服务器。',
    ],
  ),
  PolicySection(
    number: '三',
    title: '信息如何存储',
    paragraphs: [
      '**存储位置**：所有数据保存在本应用的私有目录中，'
          '其他应用无法访问。',
      '**加密方式**：加密日记使用 SQLite3MultipleCiphers 进行整库加密，'
          '密钥由你的密码经 PBKDF2-HMAC-SHA256（10 万次迭代）派生。',
      '**存储期限**：数据保存至你主动删除或卸载本应用为止。'
          '卸载应用会一并删除全部本地数据，此操作不可恢复。',
      '**密码不可找回**：加密日记的密码不保存在任何位置，'
          '我们无法为你恢复。这是本地加密的必然结果。',
    ],
  ),
  PolicySection(
    number: '四',
    title: '信息的共享、转让与公开披露',
    paragraphs: [
      '**我们不出售你的信息。**',
      '**我们不共享你的信息。**',
      '**我们不转让你的信息。**',
      '**我们不公开披露你的信息。**',
      '本应用不包含任何广告 SDK、分析 SDK 或崩溃上报 SDK。',
    ],
  ),
  PolicySection(
    number: '五',
    title: '第三方服务',
    paragraphs: [
      '本应用在以下场景会访问第三方服务，均为**由你主动触发**：',
      '**AniList**（anilist.co）\n'
          '用途：当你搜索的角色不在本地数据集内时，向 AniList 查询角色信息。\n'
          '传输内容：仅你输入的搜索关键词，不含任何设备或身份信息。\n'
          '隐私政策：https://anilist.co/privacy',
      '**GitHub**（github.com）\n'
          '用途：当你主动点击「检查更新」时，查询最新版本号。\n'
          '传输内容：无，仅发起一次标准 HTTP 请求。\n'
          '隐私政策：https://docs.github.com/site-policy/privacy-policies',
    ],
  ),
  PolicySection(
    number: '六',
    title: '你的权利',
    paragraphs: [
      '**访问**：你可以在应用内随时查看自己录入的全部数据。',
      '**更正**：你可以编辑或修改任何已录入的内容。',
      '**删除**：你可以删除单条数据，也可以在设置中清空全部数据。',
      '**导出**：你可以随时将数据导出为 JSON 文件带走。',
      '**撤回同意**：卸载应用即视为撤回对本政策的同意。',
    ],
  ),
  PolicySection(
    number: '七',
    title: '未成年人保护',
    paragraphs: [
      '本应用不面向不满 14 周岁的儿童。',
      '若你是未成年人，请在监护人指导下使用本应用，'
          '特别是涉及个人日记内容时。',
      '由于本应用不收集任何信息，'
          '不存在向第三方提供未成年人信息的情形。',
    ],
  ),
  PolicySection(
    number: '八',
    title: '本政策的更新',
    paragraphs: [
      '本政策可能随功能变更而更新。',
      '重大变更（如新增联网功能、改变数据处理方式）'
          '会在应用内以弹窗形式通知你，并要求重新确认。',
      '当前版本：$kPolicyVersion，更新于 $kPolicyUpdatedAt。',
    ],
  ),
  PolicySection(
    number: '九',
    title: '联系我们',
    paragraphs: [
      '如对本政策有任何疑问、意见或建议，'
          '可通过以下方式联系：',
      '运营者：$kOperatorName\n'
          '联系方式：$kOperatorContact',
      '我们会在收到后 15 个工作日内回复。',
    ],
  ),
];
