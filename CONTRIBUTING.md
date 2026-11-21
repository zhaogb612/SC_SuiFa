# 贡献指南 · Contributing

感谢你对 **角色生日簿** 的关注。本文档说明如何参与本项目的开发、报告问题与提交改进。

---

## 目录

- [行为准则](#行为准则)
- [我可以如何贡献](#我可以如何贡献)
- [报告问题](#报告问题)
- [提交代码](#提交代码)
- [分支与提交规范](#分支与提交规范)
- [代码规范](#代码规范)
- [测试要求](#测试要求)
- [文档贡献](#文档贡献)

---

## 行为准则

参与本项目即表示你同意遵守 [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md)。请保持友善、就事论事。

---

## 我可以如何贡献

### 不需要写代码

- 报告 Bug 或体验问题
- 补充或修正角色生日数据（通过 Issue 提供来源链接）
- 改进文档、修正错别字
- 提出功能建议
- 帮助测试不同机型的兼容性（**尤其欢迎国产 ROM 的实测反馈**）

### 需要写代码

- 修复 `good first issue` 标签的 Issue
- 实现路线图中的功能
- 补充单元测试
- 性能优化

---

## 报告问题

请在提交 Issue 前**先搜索现有 Issue**，避免重复。

### Bug 报告

使用 [Bug Report 模板](.github/ISSUE_TEMPLATE/bug_report.md)，并务必包含：

| 信息 | 说明 |
|---|---|
| 应用版本 | 设置页可查看，或 `flutter --version` 输出 |
| Android 版本 | 如 Android 14 / API 34 |
| 设备型号 | 如 Xiaomi 14、Samsung S23（**国产 ROM 尤为重要**） |
| 复现步骤 | 越具体越好，最好 1→2→3 列清 |
| 期望行为 vs 实际行为 | — |
| 日志 | `flutter run` 的控制台输出，或用 `adb logcat` 抓取 |
| 截图 / 录屏 | 界面问题请附上 |

> **提醒相关的问题**请额外说明：是否授予了通知权限、精确闹钟权限、是否加入了电池优化白名单。

### 功能建议

使用 [Feature Request 模板](.github/ISSUE_TEMPLATE/feature_request.md)，请说明：

- 你遇到的实际场景（而不是直接给出实现方案）
- 为什么现有功能无法满足
- 你设想的方案（可选）

---

## 提交代码

### 1. 准备环境

```bash
# Fork 本仓库后
git clone https://github.com/<your-name>/birthday-book.git
cd birthday-book

# 需要 Flutter 3.44.0+
flutter --version
flutter pub get
dart run build_runner build --delete-conflicting-outputs
```

### 2. 创建分支

```bash
git checkout -b feat/your-feature-name
# 或
git checkout -b fix/issue-123
```

### 3. 开发并验证

```bash
dart format .
flutter analyze
flutter test
```

三者必须全部通过。

### 4. 提交并推送

```bash
git add .
git commit -m "feat(reminder): 支持自定义提醒提前天数"
git push origin feat/your-feature-name
```

### 5. 发起 Pull Request

- 标题清晰描述改了什么
- 描述中关联相关 Issue（`Closes #123`）
- 附上截图（涉及 UI 变更时**必须**）
- 说明测试情况

---

## 分支与提交规范

### 分支命名

| 前缀 | 用途 | 示例 |
|---|---|---|
| `feat/` | 新功能 | `feat/encrypted-diary` |
| `fix/` | 缺陷修复 | `fix/leap-year-birthday` |
| `docs/` | 文档 | `docs/api-spec` |
| `refactor/` | 重构 | `refactor/notification-service` |
| `test/` | 测试 | `test/birthday-calculator` |
| `chore/` | 构建、依赖等杂项 | `chore/bump-drift` |

### 提交信息

采用 [Conventional Commits](https://www.conventionalcommits.org/)：

```
<type>(<scope>): <subject>

[optional body]

[optional footer]
```

**type**：`feat` · `fix` · `docs` · `style` · `refactor` · `perf` · `test` · `build` · `ci` · `chore` · `revert`

**scope**（建议）：`reminder` · `diary` · `home` · `settings` · `db` · `api` · `ui` · `ci`

**示例**：

```
feat(reminder): 支持自定义提醒提前天数

原实现固定为提前 3 天 + 当天，改为用户可配置 0-30 天内任意值。

Closes #42
```

```
fix(home): 修正 2 月 29 日生日在平年的天数计算

平年时将 2/29 回退为 2/28，避免出现负数天数。

Closes #57
```

### PR 合并

- 至少 1 位维护者 Approve
- CI 全部通过
- 无冲突
- 使用 **Squash Merge** 保持主干历史整洁

---

## 代码规范

### 总体要求

- 遵循 [`analysis_options.yaml`](analysis_options.yaml) 中的全部 lint 规则
- `dart format` 格式化（行宽默认 80）
- 公共 API 必须有文档注释（`///`）

### 分层约束

```
features/  ──依赖──▶  domain/
    │                    ▲
    └──依赖──▶ data/ ────┘
```

| 层 | 允许依赖 | 禁止 |
|---|---|---|
| `domain/` | 仅 Dart 标准库、`intl` | **禁止** import `flutter/*`、`data/*` |
| `data/` | `domain/`、数据相关包 | 禁止 import `features/*` |
| `features/` | `domain/`、`data/`、`core/` | 禁止直接访问数据库实例 |
| `core/` | 任意底层包 | 禁止 import `features/*`、`data/*` |

> `domain/` 层保持纯 Dart 是为了让出生日期计算等核心逻辑**可以脱离 Flutter 环境单元测试**。

### 本项目特有约定

#### 1. 图标：全 SVG，禁用 Material 图标

❌ **禁止**：

```dart
Icon(Icons.cake)                    // Material 字体图标
Text('🎂 今天生日')                  // emoji
```

✅ **正确**：

```dart
AppIcon(AppIcons.cake, size: 24, color: AppColors.primary)
Text('今天生日')
```

此规则由 CI 脚本 `scripts/check-no-material-icons.ps1` 强制执行。

#### 2. 颜色：只用设计令牌

❌ **禁止**：

```dart
Color(0xFF2E6BE6)
Colors.blue
```

✅ **正确**：

```dart
AppColors.primary
```

设计令牌定义见 [docs/07-UI设计规范.md](docs/07-UI设计规范.md)。

#### 3. 日志：禁止 `print`

使用 `package:logger`：

```dart
final _log = Logger();
_log.i('Reminder scheduled: $fireAt');
```

#### 4. 异步：不要遗漏 `await`

`unawaited_futures` lint 已开启。确需"发射后不管"时显式使用 `unawaited()`。

#### 5. 日期计算：必须走 `BirthdayCalculator`

不要在 UI 层手写日期逻辑。所有与生日相关的计算统一走：

```dart
final days = BirthdayCalculator.daysUntil(birthMonth: 2, birthDay: 29);
```

并附带单元测试。

---

## 测试要求

| 类型 | 要求 |
|---|---|
| **领域层逻辑** | 必须覆盖所有边界：闰年、跨年、当天、明天 |
| **数据层** | Repository 的正常路径 + 异常路径 |
| **UI** | 关键交互路径的 Widget 测试（非穷举） |
| **回归** | 修复 Bug 的 PR **必须**附带能复现该 Bug 的测试 |

运行：

```bash
flutter test
flutter test --coverage
```

新增核心逻辑而缺少测试的 PR 会被要求补充。

---

## 文档贡献

- 设计决策变更时，同步更新 `docs/` 下对应文档
- 新增依赖时，说明理由并更新 README 的「技术栈」表
- 变更数据模型时，必须更新 [docs/09-数据模型.md](docs/09-数据模型.md)

---

## 有问题？

- 先看 [docs/](docs/) 是否有答案
- 提 Issue 使用 `question` 标签
- 讨论性的想法可以开 Discussion

再次感谢你的贡献。
