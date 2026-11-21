# 脚本目录

本目录存放开发期使用的辅助脚本，**不随应用打包**。

## 脚本清单

| 文件 | 语言 | 用途 | 阶段 |
|---|---|---|---|
| `setup-env.ps1` | PowerShell | **一键搭建 Flutter + Android 开发环境** | 已验证 |
| `env.ps1` | PowerShell | **每次开发前加载环境变量并自检** | 已验证 |
| `verify_apis.dart` | Dart | 验证三个数据源 API 的真实返回结构 | P0 |
| `verify_encryption.dart` | Dart | 验证整库加密方案是否可用 | P1 已验证 |
| `fetch_characters.dart` | Dart | 抓取角色数据生成 `characters.json` | P2 |
| `check-no-material-icons.ps1` | PowerShell | CI 检查：禁用 Material 图标、emoji、硬编码颜色 | 已可用 |

> **环境搭建的完整说明见 [README.环境.md](README.环境.md)。**
> 其中记录了本项目在中国大陆网络环境下踩过的 10 个坑及对策。

---

## setup-env.ps1 / env.ps1

### 用途

固化开发环境配置。详见 [README.环境.md](README.环境.md)。

### 运行

```powershell
# 首次搭建
.\scripts\setup-env.ps1 -SourceRoot "D:\你的项目路径\birthday-book"

# 每次开发
. .\scripts\env.ps1
```

### 为什么需要

本项目在搭建过程中遇到了 10 个环境问题（中文路径、镜像源、
sdkmanager 缺陷、编码等），逐一手动处理极易遗漏。
脚本把这些对策固化，使环境可复现。

---

## verify_apis.dart

### 用途

在具备正常网络的机器上实测 Bangumi / AniList / Jikan 三个 API。

**这是项目最重要的验证工具**——当前所有 API 结论都来自官方文档阅读，
而非实际调用。运行本脚本可补齐这一缺口。

### 运行

```bash
dart run scripts/verify_apis.dart
```

### 产出

```
scripts/api-samples/
├── bangumi_*.json        # Bangumi 原始返回
├── anilist_*.json        # AniList 原始返回
├── jikan_*.json          # Jikan 原始返回
└── REPORT.md             # 验证报告
```

### 完成后要做什么

1. 打开 `REPORT.md` 核对「待确认事项」
2. 把确认后的结论回填到 `docs/03-数据接口规格.md`
3. 特别是 **Jikan 的 `birthday` 字段格式** —— 这是当前最大的未知项

---

## fetch_characters.dart

### 用途

抓取角色数据生成内置数据集。

### 运行

```bash
# 全量抓取（耗时较长，约数小时）
dart run scripts/fetch_characters.dart

# 小规模试跑
dart run scripts/fetch_characters.dart --max-subjects 100

# 只抓 AniList
dart run scripts/fetch_characters.dart --skip-bangumi
```

### 产出

`assets/data/characters.json`

### ⚠️ 当前状态

**骨架实现，尚未可运行。** 两个源的抓取函数均抛出 `UnimplementedError`。

必须先完成 P0（`verify_apis.dart`）确认真实返回结构，再实现解析逻辑。

### 限速要求

抓取时必须遵守上游限流，否则会被封 IP：

| 数据源 | 限流 | 建议间隔 |
|---|---|---|
| Bangumi | 未明确 | 500ms |
| AniList | **30 次/分钟**（当前降级状态） | 2500ms |
| Jikan | 约 60 次/分钟 | 1500ms |

脚本已按此间隔实现，**请勿调低**。

---

## check-no-material-icons.ps1

### 用途

CI 中的设计规范守门员。静态分析器无法表达「全 SVG 图标」这一约束，
因此用脚本强制检查。

### 检查项

| # | 检查 | 说明 |
|---|---|---|
| 1 | `Icon(Icons.xxx)` | Material 字体图标，应用 `AppIcon` 替代 |
| 2 | emoji 字符 | 项目全面禁用 emoji |
| 3 | `Color(0x...)` | 硬编码颜色，应用 `AppColors` |
| 4 | `Colors.red` 等 | 同上 |

### 运行

```bash
pwsh -File scripts/check-no-material-icons.ps1
```

### 豁免规则

以下文件允许定义颜色：

- `lib/core/constants/app_colors.dart` —— 设计令牌定义处
- `lib/core/theme/app_theme.dart` —— 主题装配
- `lib/core/router/app_router.dart` —— 使用 `Colors.transparent`

### 退出码

- `0` — 全部通过
- `1` — 发现问题
- `2` — 路径不存在

---

## 注意事项

- 本目录的脚本**不参与应用构建**，仅开发期使用
- 中间产物（`scripts/.cache/`、`scripts/_raw/`、`scripts/_out/`）已在 `.gitignore` 中忽略
- `scripts/api-samples/` 中的样本文件**建议提交**，作为验证记录
