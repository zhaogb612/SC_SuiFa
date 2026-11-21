# 更新日志 · Changelog

本项目的所有重要变更都会记录在此文件。

格式基于 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/)，
版本号遵循 [语义化版本](https://semver.org/lang/zh-CN/)。

---

## [Unreleased]

### 计划中

- P6：动效、数据导出 / 导入
- P4 剩余：WorkManager 每日补排程、BootReceiver 开机恢复、通知点击路由
- 加密日记：`changePassword` 尚未实现（需重新加密整库）
- UI 层尚未全部切到 `DiaryUnlockService`（加密日记页已切）

---

## [0.10.0] — 2026-11-22

**主题：持久化落地——数据真正写入 SQLite**

此前所有数据都存在内存中，关闭应用即丢失。本次完成落盘。

### 新增

- **`lib/data/repositories/drift_person_repository.dart`** — 人物落盘
  - 完整的 CRUD + 按生日排序 + 搜索
  - **创建时在事务中同时写入人物与默认提醒规则**，
    避免「人物建好了但提醒没建」的中间状态
  - 依赖外键 `ON DELETE CASCADE` 实现级联删除

- **`lib/data/repositories/drift_diary_repository.dart`** — 日记落盘
  - `DriftDiaryRepository`：普通日记，存于 `app_data.db`
  - `DriftEncryptedDiaryRepository`：加密日记，存于加密库
  - 加密日记库**不随应用启动打开**，进入模块时才解锁

- **`lib/data/repositories/diary_unlock_service.dart`** — 解锁服务
  - 集中处理「生成盐 → PBKDF2 派生 → 打开加密库 → 持久化盐与校验值」
  - **不存储主密钥本身**：主密钥每次由密码重新派生，不落盘。
    这样即使 secure storage 被读取，攻击者也拿不到密钥
  - 写入顺序有讲究：先建库成功再存盐，
    避免留下「有密码但没有库」的坏状态

- **`lib/data/services/secure_storage_service.dart`** — 完整实现
  - `FlutterSecureStorageService`：真实实现（Keystore 后端）
  - `InMemorySecureStorageService`：测试用，不涉平台通道

### 测试

新增 **28 个测试**（总计 **214 个**，全部通过）：

| 分组 | 覆盖重点 |
|---|---|
| 人物持久化 | CRUD、别名/备注往返、**外键级联删除**、排序、搜索 |
| 提醒规则 | 增删改、按提前天数排序 |
| 日记持久化 | CRUD、日期格式、心情往返、搜索 |
| 数据确在 SQLite | **绕过仓储直接查表**，确认数据真在数据库里 |

关键验证点：

- `expect(rows.first.entryDate, '2026-03-05')` — 确认日期真的存为
  `YYYY-MM-DD` 文本而非时间戳
- `expect(rules, isEmpty)` after delete — 确认 `ON DELETE CASCADE` 生效
- 换一个仓储实例查同一个库 — 确认数据在数据库而非仓储对象内

### 变更

- `main.dart` 改用 `AppDatabase` + 三个 drift 仓储，
  不再使用内存实现
- 加密日记页改调 `DiaryUnlockService`，不再直接接触仓储的加密方法

### 重要更正

上一版 CHANGELOG 说「加密尚未接入真实数据库」——
现在 `DriftEncryptedDiaryRepository` 已基于
`EncryptedDatabaseManager` 实现，加密库的打开/关闭由
`DiaryUnlockService` 驱动。

但**仍未在真机上验证**：内存数据库中测的是普通日记仓储，
加密库的真实读写需要真机（依赖 sqlite3mc 原生库）。

### 验证结果

| 项目 | 结果 |
|---|---|
| `flutter analyze` | ✅ 无 error（97 issues 均为 info/warning） |
| `flutter test --no-test-assets` | ✅ **214 个测试全部通过** |
| `flutter build apk --debug` | ✅ 构建成功（42 秒） |

---

## [0.9.0] — 2026-11-22

**主题：P5 日记模块（含加密日记与密码派生）**

### 新增

- **`lib/data/database/encrypted_database.dart`** — 密钥派生真正实现
  - `KeyDerivation.derive()`：PBKDF2-HMAC-SHA256，迭代 100,000 次
  - `KeyDerivation.generateSalt()`：用 `Random.secure()`，非伪随机
  - `KeyDerivation.verifierOf()` / `verify()`：密码校验值
    - 解决「加密库在密钥错误时只报 file is not a database」的问题，
      可立即给出明确的「密码错误」提示

- **`lib/data/repositories/diary_repository.dart`** — 日记仓储接口
  - `DiaryRepository`：普通日记
  - `EncryptedDiaryRepository`：额外提供 `setupPassword` / `unlock` /
    `lock` / `changePassword` 生命周期
  - `WrongPasswordException` / `DiaryLockedException`

- **`lib/data/repositories/in_memory_diary_repository.dart`** — 内存实现
  - 普通日记：完整 CRUD + 日期查询 + 搜索
  - 加密日记：模拟锁定生命周期（**不真正加密**，真实加密见下方说明）

- **`lib/features/diary/diary_page.dart`** — 日记首页
  - 普通日记列表（按日期倒序）
  - 右上角锁定图标进入加密日记

- **`lib/features/diary/diary_editor_page.dart`** — 日记编辑
  - 新建与编辑共用
  - 标题 + 正文 + 心情标签
  - 日期自动填充为当天

- **`lib/features/diary/encrypted_diary_page.dart`** — 加密日记
  - 三态：首次设置密码 / 已上锁 / 已解锁
  - 设置密码时**醒目警告「密码无法找回」**
  - 离开页面自动上锁

- **`lib/features/diary/diary_providers.dart`** — 状态管理
  - `DiaryLockController`：连续输错 5 次锁定 30 秒，之后翻倍，上限 5 分钟
  - `DiaryLockNotifier`：用 Notifier 而非 legacy 的 StateProvider

### 测试

新增 **28 个测试**（总计 **186 个**，全部通过）：

| 分组 | 覆盖重点 |
|---|---|
| 普通日记 | CRUD、排序、按日期查询、搜索 |
| 加密日记生命周期 | 设置密码、上锁、解锁、改密码、未解锁时拒绝访问 |
| 连续输错锁定 | 前 4 次不锁、第 5 次锁 30 秒、翻倍、上限 5 分钟、成功后重置 |

### 验证结果

| 项目 | 结果 |
|---|---|
| `flutter analyze` | ✅ 无 error（91 issues 均为 info/warning） |
| `flutter test --no-test-assets` | ✅ **186 个测试全部通过** |
| `flutter build apk --debug` | ✅ 构建成功（52 秒） |

### ⚠️ 重要说明：加密尚未接入真实数据库

当前 `InMemoryEncryptedDiaryRepository` 只模拟「需解锁才能访问」的行为，
**不进行真实加密**，且数据存在内存中。

真正可用的加密还需要：

1. 实现 `DriftDiaryRepository`（普通日记落盘）
2. 实现基于 `EncryptedDatabaseManager` 的加密日记仓储
3. 把密钥存入 `flutter_secure_storage`

`EncryptedDatabaseManager` 与 `KeyDerivation` 均已就绪并通过验证
（P1 阶段 7/7 通过），接上仓储即可。

### 修复

- `crypto` 与 `cryptography` 都导出 `Hmac`，导致名称冲突。
  `crypto` 改为带前缀导入
- Riverpod 3.x 已将 `StateProvider` 移入 `legacy.dart`，
  改用 `NotifierProvider` + `Notifier`

---

## [0.8.0] — 2026-11-22

**主题：P3 核心界面完成，应用首次具备完整使用流程**

至此，用户已经可以：搜索角色 → 添加 → 查看倒计时 → 编辑 → 删除。
配合 P4 的提醒系统，应用已可作为日常工具使用。

### 新增

- **`lib/features/home/add_person_page.dart`** — 添加人物
  - 搜索内置数据集（中文 / 拼音 / 日文 / 罗马音均可）
  - 搜索无结果时引导手动录入
  - 一键添加，自动带默认提醒规则

- **`lib/features/home/person_edit_page.dart`** — 新增 / 编辑人物
  - 同一页面兼顾新建与编辑
  - 类型切换（动漫角色 / 身边的人）
  - 月日下拉选择，切换月份时自动修正非法日期（如 4/31）
  - 2/29 生日时提示「平年按 2/28 提醒」
  - 删除需二次确认

- **`lib/features/home/person_detail_page.dart`** — 人物详情
  - 大号倒计时（当天显示蛋糕图标而非「0 天」）
  - 生日 + 星座
  - 提醒规则列表（显示启用/停用状态）
  - 编辑入口

- **`lib/features/settings/settings_page.dart`** — 设置页
  - 提醒 / 数据 / 关于 三个分组
  - 显示数据集版本与条目数

- **`lib/core/router/app_router.dart`** 重写
  - 改用 `StatefulShellRoute.indexedStack`，三个 Tab 各自保留导航栈
  - 在生日簿点进详情后切到设置再切回，仍在详情页

- **`assets/icons/`** — 24 个 SVG 图标
  - 由 `scripts/gen-icons.ps1` 统一生成，非手工绘制
  - 统一规格：24×24 视口、1.5 描边、圆角端点、`currentColor`
  - 已验证全部打包进 APK

- **`scripts/gen-icons.ps1`** — 图标生成脚本
  - 用脚本生成为保证 24 个图标的风格完全一致
  - 调整风格时只改脚本一处

### 变更

- `CharacterRecordView` 补充 `month` / `day` / `source` 字段
  （添加人物时需要它们构造 `Person`）

### 修复

- `app_router.dart` 中 3 处硬编码颜色 `Color(0xFF2E6BE6)`，
  改用 `AppColors.primary` 令牌（由 design-guard 捕获）
- 新页面遗漏 `core/providers.dart` 导入，导致
  `personRepositoryProvider` 未定义

### 验证结果

| 项目 | 结果 |
|---|---|
| `flutter analyze` | ✅ 无 error（68 issues 均为 info/warning） |
| `flutter test --no-test-assets` | ✅ 158 个测试全部通过 |
| `flutter build apk --debug` | ✅ 构建成功（21 秒） |
| SVG 图标打包 | ✅ 24 个全部在 APK 内 |
| design-guard | ✅ 通过（39 个文件） |

### 当前应用能力

```
搜索「雷姆」→ 添加 → 首页显示「还有 N 天」
              ↓
            点进详情 → 大号倒计时 + 星座 + 提醒规则
              ↓
            编辑 → 改生日 / 备注 / 类型
              ↓
            删除（二次确认）
```

### 尚未完成

- 日记模块（P5）
- 数据导出 / 导入（P6）
- 通知点击跳转（payload 已生成，路由未接）
- WorkManager 与 BootReceiver（P4 剩余）
- 24 个图标的视觉校正（当前是几何图形，未做像素级打磨）

---

## [0.7.0] — 2026-11-22

**主题：P4 提醒系统（排程算法 + 通知服务 + 权限中心）**

### 新增

- **`lib/data/services/reminder_scheduler.dart`** — 排程算法（纯 Dart，可完整测试）
  - `ReminderScheduler.plan()`：把「人物 + 规则」翻译成「待排程提醒列表」
  - 支持排程窗口（默认 60 天）与全局上限（默认 200 条）
  - 跨年、闰年 2/29 回退、窗口边界全部处理
  - `PlannedReminder` 自带通知标题/正文/payload，避免排程阶段再查库

- **`lib/data/services/reminder_planner.dart`** — 排程引擎（重写）
  - 把算法与通知服务串起来
  - **整体重建**而非差量更新：改名/改生日/改时间都会影响已有排程，
    差量比对易漏；200 条量级下整体重建开销可接受
  - 异常不崩溃：排程失败时返回空结果并记录日志

- **`lib/data/services/notification_service.dart`** — 通知服务（完整实现）
  - 时区初始化（`flutter_timezone` + `timezone`）
  - 通知渠道创建、权限申请、冷启动处理
  - 精确/非精确模式切换
  - ⚠️ **API 适配**：`flutter_local_notifications` 23.x 起全部改为
    命名参数（`initialize({settings:})`、`zonedSchedule({id:})`、
    `cancel({id:})`）。网上 17.x/18.x 的位置参数示例会编译失败

- **`lib/features/settings/permission_providers.dart`** — 权限状态管理
  - `AppPermission` 枚举：每项自带「用途说明」与「拒绝后的影响」
  - `PermissionHandlerService`：封装 `permission_handler`
  - 处理「永久拒绝」场景（`permanentlyDenied` → 引导去系统设置）

- **`lib/features/settings/permissions_page.dart`** — 权限中心界面
  - 每项独立开关 + 用途说明 + 降级提示
  - 底部诚实说明国产 ROM 的后台限制

- **`test/data/fake_notification_service.dart`** — 通知服务的测试替身

### 测试

新增 **46 个测试**（总计 **158 个**，全部通过）：

| 文件 | 数量 | 覆盖重点 |
|---|---|---|
| `reminder_scheduler_test.dart` | 29 | 窗口边界、跨年、闰年、去重、截断 |
| `reminder_planner_test.dart` | 17 | 与通知服务协作、重建清空、错误处理 |

关键边界用例：
- 今天已过提醒时刻 → 不排程
- 今天未到提醒时刻 → 排程
- 12/25 查 1/5 生日 → 排到次年 1/5
- 1/2 生日提前 3 天 → 落在 12/30
- 2027 平年 2/29 生日 → 回退到 2/28
- 2028 闰年 2/29 → 正常 2/29
- 超出 60 天窗口 → 不排程
- 超出 200 条上限 → 截断且保留时间最近的

### 验证结果

| 项目 | 结果 |
|---|---|
| `flutter analyze` | ✅ 无 error（38 issues 均为 info/warning） |
| `flutter test --no-test-assets` | ✅ **158 个测试全部通过** |
| `flutter build apk --debug` | ✅ 构建成功（76 秒） |

### 尚未完成（P4 剩余）

- WorkManager 每日补排程
- BootReceiver 开机恢复排程
- 通知点击后的路由跳转（payload 已生成，路由未接）
- 分机型后台保活引导页

> 这几项都需要在真机上验证，建议与真机测试一并完成。

---

## [0.6.0] — 2026-11-22

**主题：P0 API 实测完成，修正了一个关键架构假设**

### ⚠️ 重大发现

**AniList 的搜索不支持中文和日文。**

实测同一角色三种语言搜索：

| 搜索词 | 返回 | 正确 |
|---|---|---|
| `Rem`（罗马音） | Rem / レム | ✅ |
| `レム`（日文） | 五条悟、利威尔 | ❌ |
| `雷姆`（中文） | 五条悟、利威尔 | ❌ |

AniList 的 `search` 只匹配罗马音/英文，中日文匹配失败后
**退化为按收藏数排序的热门角色**。中文用户输入「雷姆」会得到「五条悟」。

这直接推翻了「AniList 可作为中文检索主源」的原假设。

### 连通性实测

| 数据源 | 结果 |
|---|---|
| **Bangumi** | ❌ 不可达。DNS 污染 + SNI 阻断（详见报告） |
| **AniList** | ✅ 可用，限流实测 `X-RateLimit-Limit: 30` |
| **Jikan** | ❌ 不可达（TCP 超时） |

Bangumi 的诊断证据链：本地 DNS 返回虚假 IP → DoH 拿到真实 IP（Cloudflare）
→ 真实 IP 的 443 端口可连通 → 但 `curl --resolve` 的 TLS 握手仍被 RST。
说明除 DNS 污染外还有基于 SNI 的主动阻断。

已尝试且失败的绕过：网页镜像（不代理 API）、3 个 CORS 代理、
`curl --resolve` + 真实 IP。

### 新增

- **`scripts/api-samples/P0-验证报告.md`** — 完整的验证记录与证据链
- **数据集支持拼音检索**（应对中文检索不可用）
  - `CharacterRecord` 新增 `nameNative` / `pinyin` / `pinyinInitials`
  - `allNames` 扩展到 6 类：显示名、日文名、罗马音、别名、拼音全拼、拼音首字母
  - `normalizeName` 增加间隔符处理（`·`、`・`、`.`、`-`）
  - 使用户输入 `雷姆`、`leimu`、`lm`、`Rem`、`レム` 都能命中

- **`assets/data/characters.json`** 占位数据更新为 4 条，
  包含完整的名称/拼音字段，作为格式参考

- 拼音检索的 9 个单元测试

### 变更

- **`docs/03-数据接口规格.md`** 新增 §0「P0 实测结论」，
  并重写 §1 总体策略：内置数据集从「优化项」升级为「唯一可行方案」
- **`assets/data/README.md`** 重写格式说明，解释为什么需要三个名称字段

### 验证结果

| 项目 | 结果 |
|---|---|
| `flutter analyze` | ✅ 无 error（31 issues 均为 info/warning） |
| `flutter test --no-test-assets` | ✅ **112 个测试全部通过** |

### 一个行为说明

测试暴露了搜索的一个既有设计选择：当关键字与某条记录的拼音**完全相等**时，
走「精确命中」并直接返回，不再做前缀扫描。

例如 `lei` 精确等于「雷」的拼音，因此只返回「雷」而非「雷姆」。
这是刻意的优先级设计（精确优先于模糊），已补充测试说明该行为。

### 已知限制

- **Jikan 的 `birthday` 字段格式仍然未知** —— 该源不可达，无法验证。
  若将来需要，须在可访问环境中单独跑 `verify_apis.dart`
- Bangumi 数据需通过代理抓取，`fetch_characters.dart` 尚未实现该支持
- `characters.json` 仍为 4 条占位数据，真实数据集未生成

---

## [0.5.0] — 2026-11-22

**主题：完成首次端到端验证（编译 / 测试 / 加密 / 打包）**

这是项目第一次真正跑通，此前所有代码均未经编译。

### 新增

- **`scripts/setup-env.ps1`** — 一键搭建 Flutter + Android 开发环境
  - 自动检测并创建 ASCII 路径联接（规避中文路径缺陷）
  - 国内镜像下载 Flutter SDK（实测 30 MB/s，官方源仅 0.2 MB/s）
  - 固定使用含经典 sdkmanager 的 cmdline-tools 版本
  - 幂等：已安装部分自动跳过

- **`scripts/env.ps1`** — 每次开发前加载环境变量并自检
  - 检查 Flutter / Android SDK / NDK / Java / 依赖 / 代码生成
  - 报告问题并给出修复建议

- **`scripts/templates/env.ps1.template`** — 环境文件模板
- **`scripts/README.环境.md`** — 环境搭建完整说明（含 10 个已固化的问题）
- **`android/`** — 完整的 Android 工程（由 `flutter create` 生成后定制）

### 验证结果

| 项目 | 结果 |
|---|---|
| `flutter pub get` | ✅ 161 个包 |
| `build_runner` | ✅ 63 个产物 |
| `flutter analyze` | ✅ error/warning 清零 |
| `flutter test --no-test-assets` | ✅ **103 个测试全部通过** |
| `verify_encryption.dart` | ✅ **7/7 通过** |
| `flutter build apk --debug` | ✅ 173.5 MB APK，含三架构加密库 |

### 修复的真实缺陷

1. **`BirthdayCalculator.zodiacSign` 星座全部偏移一位**
   - 原因：边界表语义理解错误，把「该月分界日之后开始的星座」
     当成了「该月的星座」
   - 影响：2 月 2 日被算成摩羯座（应为水瓶座），全部生日都错
   - 修正：重写逻辑并补充说明注释

2. **2 个测试的期望值是错的**（代码本身正确）
   - `2026-03-25 → 2027-03-24` 应为 **364** 天，测试写的 365
   - `2024-03-01 → 2025-02-28` 应为 **364** 天，测试写的 365
   - 用 Python `date` 独立验算后修正测试断言

3. **`verify_encryption.dart` 的加密检测方式错误**
   - 原因：SQLite3MultipleCiphers **不提供** `PRAGMA cipher_version`
     （那是 SQLCipher 的接口），导致「加密已生效」被误判为失败
   - 修正：先查 `PRAGMA cipher`（返回 `chacha20`），回退到 `cipher_version`

4. **`drift` 表定义冲突**：`Persons` 同时使用 `autoIncrement()`
   与 `primaryKey` 覆写，导致 build_runner 警告

5. **`sqlite3` 的 `dispose()` 已弃用**，改为 `close()`（3 处 + 脚本 5 处）

6. **`env.ps1` 中文乱码撕裂引号配对**
   - 原因：PowerShell 5.1 读取无 BOM 的 UTF-8 文件时按系统 ANSI(GBK) 解码
   - 修正：所有 `.ps1` 以 **UTF-8 with BOM** 保存

### 变更

- **`pubspec.yaml`** 版本约束按实际可用版本修正：
  `drift_dev` 2.35.4→2.35.3、`flutter_riverpod` 3.0.0→3.5.0、
  `go_router` 16.0.0→18.1.4、`build_runner` 2.4.13→2.17.1 等 16 项
- **`pubspec.yaml`** 新增 `hooks.user_defines.sqlite3.url_pattern`
  指向 `gh-proxy.com` 镜像（GitHub Releases 直连超时）
- **`android/app/build.gradle.kts`** 显式指定 `compileSdk = 37`、
  `minSdk = 26`、`targetSdk = 37`，并启用 core library desugaring
- **`android/settings.gradle.kts`** 移除 `gradlePluginPortal()`
  （其 CDN 在国内会导致构建挂起），改用阿里云 Maven 镜像
- **`android/build.gradle.kts`** 同样加入阿里云镜像
- **`android/gradle/wrapper/gradle-wrapper.properties`** 指向腾讯云镜像
- **`android/gradle.properties`** 注入 `FLUTTER_STORAGE_BASE_URL`
  到 Gradle daemon（否则引擎制品从 storage.googleapis.com 下载会挂起）
- **`android/.gitignore`** 取消忽略 `gradle-wrapper.jar` / `gradlew`
  （Flutter 模板默认忽略，导致 clone 后无法构建）
- `analysis_options.yaml` 排除 `android/**`
- `test/widget_test.dart` 删除（`flutter create` 生成的模板测试，与本项目无关）

### 已知限制

- 未在**实体设备**上安装运行（仅验证了打包）
- P0 的 `verify_apis.dart` 尚未运行，Jikan 的 `birthday` 字段格式仍未知
- `KeyDerivation.derive` 仍为占位实现（故意抛异常）
- `characters.json` 仍为 3 条占位数据
- 内存仓储未替换为 `DriftPersonRepository`，重启后数据丢失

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
