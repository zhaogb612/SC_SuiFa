<div align="center">

<img src="assets/icons/cake.svg" width="88" alt="岁笺">

# 岁笺

**记住每一个重要的日子**

动漫角色生日倒计时 · 加密日记 · 备忘录 · 农历日历

[![Flutter](https://img.shields.io/badge/Flutter-3.50-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.14-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![Android](https://img.shields.io/badge/Android-8.0%2B-3DDC84?logo=android&logoColor=white)](https://www.android.com)
[![License](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

</div>

---

## 这是什么

一个 Android 应用，做三件事：

**① 生日倒计时**
内置 829 个热门动漫角色生日，打开就能看到「还有几天」。身边人的生日也能记，可以设提前提醒。

**② 加密日记**
带密码保护的日记本。换手机时导出加密备份，图片、录音、附件全都打包。

**③ 农历日历**
按月查谁过生日，每格显示农历，点开看星座、节气、黄历宜忌。

---

## 界面

<div align="center">

| 生日簿 | 日记 | 日历 |
|:---:|:---:|:---:|
| 三段式分组<br>7 天内单独列出 | 富文本编辑<br>图片转 WebP | 农历 + 星座<br>黄历宜忌 |

</div>

全站蓝白配色，图标全部手绘 SVG（25 个），不用任何图标字体或表情符号。

---

## 快速开始

```bash
# 需要 Flutter 3.50+ 与 Android SDK 37
git clone <你的仓库地址>
cd birthday-book
flutter pub get
flutter build apk --release --split-per-abi
```

产物在 `build/app/outputs/flutter-apk/`，安装 `app-arm64-v8a-release.apk`。

> **为什么用 `--split-per-abi`**
> 默认的 universal APK 会把 arm64 / armv7 / x86_64 三种架构的库全打进去，约 100 MB。
> 分开打，单个只有 20–30 MB。绝大多数手机是 arm64。

---

## 功能一览

<table>
<tr><td width="50%" valign="top">

### 生日簿
- 829 个内置角色（离线可搜）
- 在线搜索补充（Bangumi / AniList）
- 搜索结果自动缓存 30 天
- 三段式分组：当日 / 最近 7 天 / 全部
- 头像从相册选或拍照
- 年份可选，显示年龄

</td><td width="50%" valign="top">

### 提醒
- 提前 0/1/2/3/5/7/14/30 天
- 可设具体时刻（24 小时制）
- 系统通知推送
- WorkManager 每 6 小时补排程
  （应用被杀后闹钟会被系统清掉）

</td></tr>
<tr><td valign="top">

### 日记
- 富文本编辑（所见即所得，不写语法）
- 圆形复选框清单
- 插入图片，自动转 WebP 压缩
- 录音，显示为可播放卡片
- 导入任意文件，显示为可点击卡片
- 加密日记：密码 + 离开自动上锁

</td><td valign="top">

### 其他
- 备忘录：待办、置顶、提醒
- 日历：农历、星座、节气、宜忌
- 导出加密备份（.sjb，含全部附件）
- 深色 / 浅色 / 跟随系统
- 动态取色（Android 12+）

</td></tr>
</table>

---

## 技术栈

| 层 | 选型 | 为什么 |
|---|---|---|
| 框架 | Flutter 3.50 | 一套代码，控件表现可预期 |
| 状态 | Riverpod 3.5 | 编译期安全，不依赖 context |
| 路由 | go_router 18 | `StatefulShellRoute` 保留各 Tab 导航栈 |
| 数据库 | drift 2.35 + sqlite3 | 类型安全 SQL；加密库用 SQLite3MultipleCiphers |
| 富文本 | flutter_quill 11 | 支持自定义 embed（图片/录音/文件卡片） |
| 加密 | AES-256-GCM + PBKDF2 | 备份 200k 轮，日记解锁 60k 轮（走 isolate） |

**几个刻意的取舍：**

- **农历用本地库而非 API** — 历法计算是确定性的，接 API 只会带来「没网就看不到」和服务器依赖
- **图片用纯 Dart 编码** — 原生压缩库需要 Kotlin 1.8.20 编译器（52 MB jar），在本项目环境反复下载卡死。纯 Dart 慢 1–2 秒，但构建稳定
- **日历自己画** — 只需「月视图 + 每天几个生日」，引入 `table_calendar` 反而要迁就它的主题体系

---

## 项目结构

```
lib/
├── core/              主题、常量、路由、Provider
│   ├── constants/     调色板、尺寸、文本样式
│   └── theme/         明暗主题、主题设置
├── data/
│   ├── database/      drift 表定义与迁移
│   ├── repositories/  数据访问（drift 实现 + 加密实现）
│   └── services/      业务服务（提醒、备份、图片、录音…）
├── domain/models/     不可变模型
├── features/          按功能分模块
│   ├── home/          生日簿
│   ├── diary/         日记（含加密日记）
│   ├── memo/          备忘录
│   ├── calendar/      日历
│   ├── settings/      设置、备份、说明、关于
│   └── splash/        启动页
└── shared/widgets/    共享组件（图标、卡片、步骤条…）
```

---

## 开发

```bash
flutter analyze                        # 静态检查
flutter test --no-test-assets          # 328 个测试
dart run build_runner build --force-jit # 改表结构后重新生成 drift 代码
```

**改数据库表之后必须重跑 build_runner**，否则生成的 `.g.dart` 与表定义不一致。

### 数据来源

| 源 | 用途 | 说明 |
|---|---|---|
| 内置 `assets/data/characters.json` | 829 个热门角色 | 离线可搜，构建时打包 |
| [Bangumi](https://bgm.tv) 反代 | 在线搜索、详情 | 中文名最全 |
| [AniList](https://anilist.co) GraphQL | 补充（日文名、罗马音） | Bangumi 无结果时兜底 |

抓取脚本在 `scripts/`，可重新生成内置数据集。

---

## 已知限制

**如实列出，不粉饰：**

1. **很多角色没有官方生日**
   Bangumi 和 AniList 都查不到的角色（如灰原哀、绫波丽），只能手动录入。
   这不是应用缺陷——是官方确实没公布。

2. **后台提醒不保证 100% 送达**
   国产 ROM（荣耀/小米/华为）会激进冻结后台。WorkManager 能大幅改善，
   但用户仍需手动开启「自启动」和「允许后台活动」。

3. **在线搜索首屏快、补齐慢**
   搜索结果秒出，但详情（生日/头像）逐条补齐，12 条约需 7 秒。
   突发并发会拖垮 Bangumi 反代，这是实测结果。

4. **加密日记忘记密码无法恢复**
   密钥由密码派生，没有后门，也没有找回途径。这是加密的代价。

---

## 许可证

[MIT](LICENSE) © 2026 岁笺 contributors

第三方依赖的许可证见各包 `LICENSE` 文件。
角色数据版权归原作品与 [Bangumi](https://bgm.tv) / [AniList](https://anilist.co) 所有，
本项目仅作个人使用展示。

---

<div align="center">

**如果这个项目帮到你，点个 ⭐ 吧**

</div>
