# 角色生日簿 · birthday-book

> 记录动漫角色与身边人的生日，用倒计时提醒你；附一本可以上锁的日记。
> 纯本地存储 · 离线优先 · 蓝白极简 · 全 SVG 图标

[![Flutter](https://img.shields.io/badge/Flutter-3.44%2B-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Platform](https://img.shields.io/badge/Platform-Android-3DDC84?logo=android&logoColor=white)](#系统要求)
[![Dart](https://img.shields.io/badge/Dart-3.12%2B-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![License](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Status](https://img.shields.io/badge/Status-设计阶段-orange.svg)](#项目状态)

---

## 目录

- [项目状态](#项目状态)
- [功能特性](#功能特性)
- [系统要求](#系统要求)
- [快速开始](#快速开始)
- [项目结构](#项目结构)
- [技术栈](#技术栈)
- [数据来源](#数据来源)
- [权限说明](#权限说明)
- [文档索引](#文档索引)
- [开发路线](#开发路线)
- [贡献指南](#贡献指南)
- [许可协议](#许可协议)

---

## 项目状态

> **✅ 已通过编译与测试验证（2026-11-22）**

本仓库已在本机完成端到端验证：

| 验证项 | 结果 |
|---|---|
| 依赖解析（`flutter pub get`） | ✅ 161 个包 |
| 代码生成（`build_runner`） | ✅ 63 个产物 |
| 静态分析（`flutter analyze`） | ✅ error/warning 清零 |
| 单元测试（`flutter test`） | ✅ **103 个全部通过** |
| 加密方案（`verify_encryption.dart`） | ✅ **7/7 通过** |
| APK 构建（`flutter build apk --debug`） | ✅ 产出可用 APK |

**已验证的关键事实**：

- 加密日记的**整库加密方案（方案 A）可行** —— SQLite3MultipleCiphers
  已成功编入 APK，`libsqlite3mc.so` 覆盖 arm64-v8a / armeabi-v7a / x86_64
- 生日计算、数据集解析、仓储排序等核心逻辑经 103 个测试验证无误
- 期间修复了 6 个真实缺陷（见 [CHANGELOG](CHANGELOG.md) 的 0.5.0 条目）

**尚未验证的**：

- 真机运行（当前仅有模拟器架构支持，未在实体设备上安装）
- P0 的 API 实测（`verify_apis.dart` 尚未运行，Jikan 字段格式仍未知）
- 提醒系统（P4）与日记 UI（P5）尚未实现

进度追踪见 [开发路线](#开发路线) 与 [docs/08-开发路线与风险.md](docs/08-开发路线与风险.md)。

---

## 功能特性

### 已规划

| 模块 | 功能 | 状态 |
|---|---|---|
| **生日簿** | 动漫角色生日检索与添加（双源 API） | 📋 规划中 |
| | 身边人生日手动录入 | 📋 规划中 |
| | 距下次生日倒计时 | 📋 规划中 |
| | 首页「今日寿星」高亮卡片 | 📋 规划中 |
| **提醒** | 可配置的提前提醒（默认提前 3 天 + 当天） | 📋 规划中 |
| | 精确闹钟 / 非精确降级 | 📋 规划中 |
| | 分机型后台保活引导 | 📋 规划中 |
| **日记** | 按日期归档的普通日记 | 📋 规划中 |
| | 整库加密的加密日记 | 📋 规划中 |
| | 指纹 / 密码解锁 | 📋 规划中 |
| **设置** | 权限中心（每项独立开关 + 用途说明） | 📋 规划中 |
| | 数据导出 / 导入 | 📋 规划中 |

### 明确不做

- ❌ 社交、云同步、账号体系（**数据永不上传**）
- ❌ 追番 / 评分 / 弹幕
- ❌ 广告与内购
- ❌ iOS / Web / 桌面端（本版本范围外）

---

## 系统要求

| 项目 | 要求 |
|---|---|
| 操作系统 | Android 8.0（API 26）及以上 |
| 目标版本 | Android 15（API 35） |
| 架构 | arm64-v8a、armeabi-v7a、x86_64 |
| 存储 | 约 50 MB（含内置角色数据集） |
| 网络 | **非必需**，仅首次检索本地库没有的角色时需要 |
| 权限 | **全部可选**，拒绝任何权限 App 均可正常使用 |

---

## 快速开始

### 前置条件

```bash
# 需要 Flutter 3.44.0 或更高版本
flutter --version

# 检查 Android 工具链
flutter doctor -v
```

> 若尚未安装 Flutter，请参考 [官方安装指引](https://flutter.dev/docs/get-started/install)。

### 一键搭建环境（推荐，尤其在中国大陆网络环境）

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
.\scripts\setup-env.ps1 -SourceRoot "$PWD"
```

脚本会自动处理：国内镜像、中文路径、SDK 版本、sdkmanager 缺陷等
10 类环境问题。详见 [scripts/README.环境.md](scripts/README.环境.md)。

### 手动搭建

```bash
git clone <your-repo-url> birthday-book
cd birthday-book

# 安装依赖
flutter pub get

# 生成 drift 数据库代码
# 注意：用 --force-jit，AOT 编译在部分环境会失败
dart run build_runner build --force-jit

# 运行测试
# 注意：用 --no-test-assets，跳过着色器打包（Flutter 3.50 的 material_ui
# 着色器在部分环境编译失败，与本项目代码无关）
flutter test --no-test-assets

# 运行（连接 Android 设备或启动模拟器）
flutter run

# 构建 release APK
flutter build apk --release --split-per-abi
```

### 开发期常用命令

```bash
flutter analyze                          # 静态分析
flutter test --no-test-assets            # 单元测试
dart format --set-exit-if-changed .      # 格式检查
flutter build apk --debug                # 快速验证打包
```

---

## 项目结构

```
birthday-book/
├── lib/
│   ├── main.dart                  # 应用入口
│   ├── app.dart                   # 根 Widget 与主题装配
│   ├── core/                      # 跨模块基础设施
│   │   ├── constants/             # 常量：颜色、尺寸、渠道 ID
│   │   ├── theme/                 # 蓝白主题与设计令牌
│   │   ├── router/                # go_router 路由表
│   │   └── utils/                 # 日期计算等纯函数
│   ├── domain/                    # 领域层（不依赖 Flutter）
│   │   └── models/                # Person / ReminderRule / DiaryEntry
│   ├── data/                      # 数据层
│   │   ├── database/              # drift 表定义与 DAO
│   │   ├── repositories/          # 仓储实现
│   │   └── services/              # 通知、API、加密、安全存储
│   ├── features/                  # 功能模块（UI + 状态）
│   │   ├── home/                  # 生日簿
│   │   ├── diary/                 # 日记
│   │   └── settings/              # 设置与权限中心
│   └── shared/widgets/            # 复用组件（含 AppIcon）
├── test/                          # 单元与 Widget 测试
├── docs/                          # 设计与架构文档
├── scripts/                       # 数据抓取与 CI 辅助脚本
├── assets/
│   ├── data/                      # 内置角色数据集 characters.json
│   └── icons/                     # SVG 图标源文件
└── .github/                       # Issue 模板与 CI 工作流
```

---

## 技术栈

| 层次 | 选型 | 版本 | 说明 |
|---|---|---|---|
| 框架 | Flutter | 3.44+ | 单代码库、UI 像素级可控 |
| 语言 | Dart | 3.12+ | — |
| 状态管理 | Riverpod | ^3.0.0 | 编译期安全的依赖注入 |
| 路由 | go_router | ^16.0.0 | 官方维护的声明式路由 |
| 数据库 | drift | ^2.35.4 | 类型安全 SQL + 响应式查询 |
| SQLite 引擎 | sqlite3 | ^3.9.1 | 经 Dart native hooks 自带预编译二进制 |
| 加密实现 | SQLite3MultipleCiphers | 随 sqlite3 打包 | 整库加密，Zlib 许可 |
| 通知 | flutter_local_notifications | ^23.0.3 | 支持精确闹钟与通知渠道 |
| 后台任务 | workmanager | ^0.10.10 | 每日补排程 |
| 密钥存储 | flutter_secure_storage | ^11.2.0 | Android Keystore 后端 |
| SVG | flutter_svg | ^2.5.0 | 全 SVG 图标方案 |

> **关于加密**：`sqlcipher_flutter_libs` **与** `sqlite3_flutter_libs` 均已废弃（EOL）。
> `sqlite3` 3.x 起通过 Dart native hooks 自带预编译二进制，加密能力由
> `pubspec.yaml` 中的 `hooks.user_defines.sqlite3.source: sqlite3mc` 启用，
> 不再需要任何 `*_flutter_libs` 辅助包。
> 详见 [docs/06-加密日记设计.md](docs/06-加密日记设计.md)。

---

## 数据来源

角色生日数据来自以下公开 API，**均为免费、只读**：

| 来源 | 协议 | 用途 | 说明 |
|---|---|---|---|
| [Bangumi](https://bgm.tv) | REST v0 | 主源（中文/国漫） | `birth_mon` / `birth_day` 为独立整数 |
| [AniList](https://anilist.co) | GraphQL | 主源（日漫） | `dateOfBirth` 为 FuzzyDate |
| [Jikan](https://jikan.moe) | REST v4 | 兜底 | MyAnimeList 镜像 |

### 架构约定

为避免触发上游限流（AniList 当前实际限制为 **30 次/分钟**）并保证离线可用，本项目采用：

**内置静态数据集 + 实时 API 兜底**

角色数据由 `scripts/` 下的抓取脚本一次性生成 `assets/data/characters.json`，随应用打包；App 内通过本地 SQLite 全文检索，毫秒级响应、零网络依赖。

详见 [docs/03-数据接口规格.md](docs/03-数据接口规格.md)。

---

## 权限说明

本项目奉行 **「权限让用户自主选择」** 原则：**所有权限均非必需**，拒绝任何一项都不影响应用核心功能。

| 权限 | 何时申请 | 拒绝后 |
|---|---|---|
| 通知 | 首次添加生日时 | 无提醒，首页显示可关闭的提示条 |
| 精确闹钟 | 用户主动开启「精确提醒」 | 降级为非精确提醒（±15 分钟） |
| 忽略电池优化 | 用户主动开启「后台可靠提醒」 | 提醒可能被系统延迟 |
| 生物识别 | 首次开启加密日记时 | 降级为纯密码解锁 |
| 读取相册 | 设置自定义头像时 | 使用内置 SVG 头像 |

**不申请**的权限：相机、位置、通讯录、通话记录、短信、存储写入（使用分区存储）。

详见 [docs/04-权限设计.md](docs/04-权限设计.md)。

---

## 文档索引

| 文档 | 内容 |
|---|---|
| [01-产品需求](docs/01-产品需求.md) | 定位、用户场景、功能清单、范围边界 |
| [02-架构设计](docs/02-架构设计.md) | 分层架构、模块职责、数据流 |
| [03-数据接口规格](docs/03-数据接口规格.md) | 三源 API 详解、字段对照、限流与坑 |
| [04-权限设计](docs/04-权限设计.md) | 权限模型、申请时机、降级策略 |
| [05-提醒系统](docs/05-提醒系统.md) | 调度算法、通知渠道、边界条件 |
| [06-加密日记设计](docs/06-加密日记设计.md) | 加密方案、密钥派生、失败兜底 |
| [07-UI设计规范](docs/07-UI设计规范.md) | 色彩、字体、间距、图标、组件 |
| [08-开发路线与风险](docs/08-开发路线与风险.md) | 里程碑、风险矩阵、验收标准 |
| [09-数据模型](docs/09-数据模型.md) | 表结构、索引、迁移策略 |
| [10-验证手册](docs/10-验证手册.md) | **在真机上跑通 P0/P1 的完整操作清单** |

> **第一次接触本项目请先读 [10-验证手册](docs/10-验证手册.md)。**
> 它列出了让项目从「纸面」变成「可运行」所需的确切步骤。

---

## 开发路线

| 阶段 | 内容 | 状态 |
|---|---|---|
| **P0** | 真实 API 验证（三源实测 + 样本归档） | 🟨 脚本就绪，待运行 |
| **P1** | 加密库 Spike + 工程骨架 + 主题令牌 | 🟨 代码与验证脚本就绪，待真机验证 |
| **P2** | 数据层：数据集解析、映射、仓储、倒计时 | ✅ 已实现（测试待运行） |
| **P3** | 核心 UI：生日簿首页、今日寿星、列表项 | 🟨 首页完成，详情/搜索页待做 |
| **P4** | 提醒系统：排程、权限中心、机型引导 | ⬜ 未开始 |
| **P5** | 日记：普通日记 + 加密日记 + 生物识别 | ⬜ 未开始 |
| **P6** | 打磨：动效、空态、备份导出 | ⬜ 未开始 |

> **P0 与 P1 是整个方案的两个不确定点，必须优先验证。**
> 两个验证脚本已就绪，可在具备 Flutter 环境与正常网络的机器上直接运行：
>
> ```bash
> dart run scripts/verify_apis.dart        # P0
> dart run scripts/verify_encryption.dart  # P1
> ```
>
> 详见 [docs/08-开发路线与风险.md](docs/08-开发路线与风险.md)。

### 当前数据持久化说明

> ⚠️ **当前使用内存仓储（`InMemoryPersonRepository`），应用重启后数据丢失。**
>
> 这是刻意为之：`drift` 的代码生成需要 Flutter SDK，而搭建环境未安装。
> 内存实现让数据层与 UI 层可以先跑通、可测试，
> 待 `build_runner` 生成代码后替换为 `DriftPersonRepository`，
> 因二者实现同一接口，UI 层无需任何改动。
>
> 参见 `lib/data/repositories/person_repository.dart` 的接口定义。

---

## 贡献指南

欢迎提交 Issue 与 Pull Request。请先阅读 [CONTRIBUTING.md](CONTRIBUTING.md)。

提交前请确保：

```bash
dart format .
flutter analyze
flutter test
```

均通过。

---

## 许可协议

本项目基于 [MIT License](LICENSE) 开源。

### 第三方资源

- 角色数据版权归各原作方及 [Bangumi](https://bgm.tv)、[AniList](https://anilist.co)、[MyAnimeList](https://myanimelist.net) 所有，本项目仅作个人学习与展示用途。
- 图标来源：[Phosphor Icons](https://phosphoricons.com)（MIT）、[Lucide](https://lucide.dev)（ISC）。
