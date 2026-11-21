# 更新日志 · Changelog

本项目的所有重要变更都会记录在此文件。

格式基于 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/)，
版本号遵循 [语义化版本](https://semver.org/lang/zh-CN/)。

---

## [Unreleased]

### 计划中

- P0：三源真实 API 验证与样本归档（脚本已就绪）
- P1：加密方案真机验证（脚本已就绪）
- P3 剩余：人物详情页、搜索页、新增/编辑页、24 个 SVG 图标
- P4：提醒排程引擎与权限中心
- P5：普通日记与加密日记
- P6：动效、空态与数据备份导出

---

## [0.4.0] — 2026-11-21

**主题：首个可渲染界面**

### 新增

- **`lib/features/home/home_page.dart`** — 生日簿首页
  - 今日寿星卡片 + 即将到来列表 + 空态
  - 加载态、错误态（含重试）
  - FAB 添加入口

- **`lib/features/home/widgets/today_star_card.dart`** — 今日寿星渐变卡片
- **`lib/features/home/widgets/birthday_tile.dart`** — 生日列表项
- **`lib/shared/widgets/app_widgets.dart`** — 通用组件
  - `AppAvatar`：本地文件 > 远程 URL > 首字母占位
  - `EmptyState`：四要素齐全
  - `LoadingState` / `ErrorState` / `SectionHeader`

- **`lib/core/providers.dart`** — 依赖注入入口
- **`lib/features/home/home_providers.dart`** — 首页 Provider

- **`assets/data/characters.json`** — 3 条占位数据，确保应用可启动

### 变更

- `main.dart` 加载内置数据集并注入依赖；加载失败降级为空数据集
- `app_router.dart` 的 router 由静态单例改为 `create()`
- `app_colors.dart` 新增 `transparent` / `onPrimary` / `onPrimarySecondary`
  / `onPrimaryMuted` / `onPrimaryFill` 令牌

### 修复

- 消除 8 处 `Colors.white` 硬编码（由 design-guard 捕获）
- `birthday_tile` 引用不存在的文件，改为引用 `app_widgets.dart`
- `birthday_tile` 使用 `Icon(Icons.favorite)`，改用 `AppIcon(AppIcons.heart)`
- `app_widgets.dart` 初版把 import 写在文件中部（语法错误）
  且使用了未导入的 `String.characters` 扩展，均已修正

---

## [0.3.0] — 2026-11-21

**主题：P2 数据层**

### 新增

- **`lib/domain/models/birthday_countdown.dart`** — 倒计时语义化描述
  - 四种临近程度、三套文案（headline / headlineFor / body）
  - UI 与通知共用一套规则，避免不一致

- **`lib/data/services/character_dataset.dart`** — 数据集解析与搜索
  - 脏数据单条跳过；日期合法性校验（13 月、4/31、2/30 剔除，2/29 保留）
  - 名称规范化：去空白、转小写、去括号补充
  - 三级匹配：精确 > 前缀 > 子串，结果去重

- **`lib/data/database/mappers.dart`** — 模型 ↔ 数据库格式转换
  - `DateCodec`：`YYYY-MM-DD` 使字典序等于时间序
  - `AliasCodec`：手写 JSON 数组编解码，含转义
  - `EnumCodec`：枚举与存储字符串互转，未知值安全回退

- **`lib/data/repositories/in_memory_person_repository.dart`**
  - `PersonRepository` 的内存实现，让 UI 在 drift 就绪前可跑通
  - 同时作为接口的契约测试基准

- **测试**
  - `test/data/character_dataset_test.dart`
  - `test/domain/birthday_countdown_test.dart`
  - `test/data/in_memory_person_repository_test.dart`（契约测试）

### 已知限制

- 全部测试尚未实际运行（无 Flutter/Dart 环境）
- `DriftPersonRepository` 未实现
- `characters.json` 仍为占位数据

---

## [0.2.0] — 2026-11-21

**主题：P1 加密方案落地**

### 新增

- **`lib/data/database/encrypted_database.dart`** — 加密数据库管理器
  - `EncryptedDatabaseManager`：打开/关闭 SQLite3MultipleCiphers 加密库
  - 密钥以十六进制字面量传入 `PRAGMA key`，避免转义问题
  - 打开后主动探测 `sqlite_master` 以验证密钥正确性
  - `close()` 时立即释放句柄与密钥引用
  - `KeyDerivation`：PBKDF2-HMAC-SHA256 参数定义（迭代 100,000 次、盐 16 字节、密钥 32 字节）
  - 支持 `chacha20` 与 `aes256cbc` 两种 cipher

- **`scripts/verify_encryption.dart`** — P1 Spike 验证脚本
  - 自动执行 7 项加密验证并输出 PASS/FAIL 报告
  - 包含「对照组」自我校验，防止检查逻辑失效导致假阳性
  - 检测最危险的失败模式：`sqlite3mc` 未生效时 `PRAGMA key` 被静默忽略

- **`pubspec.yaml` 的 `hooks` 配置** — 启用 SQLite3MultipleCiphers
  ```yaml
  hooks:
    user_defines:
      sqlite3:
        source: sqlite3mc
  ```

### 修复

- **移除 `sqlite3_flutter_libs` 依赖**
  该包与 `sqlcipher_flutter_libs` 一同废弃，最新版 `0.6.0+eol`，
  描述为「Not used anymore, update to version 3.x of package:sqlite3 instead」。
  `sqlite3` 3.x 已通过 native hooks 自带预编译二进制，无需此辅助包。
  （这是初版 `pubspec.yaml` 中的一个真实错误，已修正。）

### 文档

- `docs/06-加密日记设计.md` §3.2 重写：从官方 hook 文档逐字核对，
  补充 `source` 全部可选值、许可证对照、供应链说明、Android 架构支持
- 新增 §3.3：说明 `sqlite3_flutter_libs` 也已废弃
- §10 Spike 清单重构为可执行的检查表，并说明每项检查的意义

### 决策记录

- 加密实现选用 **SQLite3MultipleCiphers** 而非 SQLCipher
  - 理由：SQLCipher 在 Android 上需链接 OpenSSL，体积与复杂度更高
  - 代价：需遵守 Zlib 许可证（SQLite3MultipleCiphers）
- cipher 选用 `chacha20` 而非 AES
  - 理由：移动端无 AES 硬件加速时性能更优，且 sqlite3mc 原生支持

### 已知限制

- `KeyDerivation.derive` / `generateSalt` 仍为占位实现，**故意抛出异常**
  以避免误用不安全的逻辑，待 P5 基于 `package:cryptography` 实现
- 加密方案**尚未在真机验证**：需要 Flutter 环境运行验证脚本
- `drift` 与加密库的配合（Spike 第 8 项）尚未验证

---

## [0.1.0] — 2026-11-21

### 新增

- **完整的仓库骨架**
  - Flutter 工程目录结构（`core` / `domain` / `data` / `features` / `shared` 五层）
  - `pubspec.yaml` 依赖声明（版本取自 pub.dev 官方最新元数据）
  - `analysis_options.yaml` 静态分析规则
  - `.gitignore`（Flutter + Android + 密钥文件）

- **设计文档（9 篇）**
  - `docs/01-产品需求.md` — 定位、场景、范围边界
  - `docs/02-架构设计.md` — 分层架构与数据流
  - `docs/03-数据接口规格.md` — 三源 API 详解与踩坑记录
  - `docs/04-权限设计.md` — 用户自主选择的权限模型
  - `docs/05-提醒系统.md` — 调度算法与通知渠道
  - `docs/06-加密日记设计.md` — 整库加密与密钥派生
  - `docs/07-UI设计规范.md` — 蓝白主题、设计令牌、SVG 图标规范
  - `docs/08-开发路线与风险.md` — 里程碑与风险矩阵
  - `docs/09-数据模型.md` — 表结构、索引、迁移策略

- **代码骨架**
  - 应用入口、主题系统、路由表
  - 领域模型：`Person` / `ReminderRule` / `DiaryEntry`
  - 核心工具：`BirthdayCalculator`（含边界处理与完整单元测试）
  - 数据层：drift 表定义骨架、Repository 接口
  - 服务层：通知、API 客户端、加密存储骨架
  - 共享组件：`AppIcon`（全 SVG 图标基座）

- **工程配套**
  - `.github/` Issue 模板与 PR 模板
  - GitHub Actions CI 工作流（analyze / format / test）
  - `scripts/` 数据抓取脚本骨架与图标规范检查脚本
  - `CONTRIBUTING.md` / `CODE_OF_CONDUCT.md` / `SECURITY.md`
  - MIT `LICENSE`

### 已知限制

- **未经过编译验证**：搭建环境无 Flutter SDK，`pubspec.yaml` 依赖未实际解析
- **未完成 API 实测**：搭建环境出站网络受限，三源接口的返回结构基于官方文档而非实际调用
- 所有业务代码为骨架 + TODO，尚无可用功能
- 加密方案尚未验证（P1 任务）

### 决策记录

- 平台范围锁定 **Android 单平台**（minSdk 26 / targetSdk 35）
- 框架选定 **Flutter**（UI 控制力 + 加密与通知生态成熟度）
- 加密方案选定 **`sqlite3` 3.x Native Hooks**，弃用已 EOL 的 `sqlcipher_flutter_libs`
- 精确闹钟使用 `SCHEDULE_EXACT_ALARM` 而非 `USE_EXACT_ALARM`（规避 Play 审核风险）
- 数据策略采用 **内置静态数据集 + API 兜底**（规避 AniList 30 次/分钟限流）
- 平年 2 月 29 日生日按 **2 月 28 日** 提醒
- 默认提醒为 **提前 3 天 + 当天**，各一次，09:00
- 全局排程上限 **200 条**（低于三星 500 条系统限制）

---

## 版本说明

| 版本 | 含义 |
|---|---|
| `0.x.y` | 开发阶段，接口与数据模型可能随时变更 |
| `1.0.0` | 首个正式版，功能完整且可日常使用 |
| `x.y.0` | 新增功能 |
| `x.y.z` | 缺陷修复与优化 |

---

[Unreleased]: https://github.com/<your-name>/birthday-book/compare/v0.1.0...HEAD
[0.1.0]: https://github.com/<your-name>/birthday-book/releases/tag/v0.1.0
