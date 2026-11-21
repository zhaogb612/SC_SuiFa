# 更新日志 · Changelog

本项目的所有重要变更都会记录在此文件。

格式基于 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/)，
版本号遵循 [语义化版本](https://semver.org/lang/zh-CN/)。

---

## [Unreleased]

### 计划中

- P0：Bangumi / AniList / Jikan 三源真实 API 验证与样本归档
- P1：`sqlite3` Native Hooks 加密库 Spike 验证
- P2：角色数据抓取脚本与 `characters.json` 数据集生成
- P3：生日簿核心 UI 与 SVG 图标组件库
- P4：提醒排程引擎与权限中心
- P5：普通日记与加密日记
- P6：动效、空态与数据备份导出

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
