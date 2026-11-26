# 磁盘清理

Flutter 项目的构建产物增长很快——`build/`、`.dart_tool/`、Gradle 缓存加起来轻松超过 10 GB。
这个目录下的两个脚本用来控制占用。

---

## 快速使用

```powershell
# 看一眼能清多少（不删任何东西）
powershell -ExecutionPolicy Bypass -File .\cleanup-disk.ps1 -DryRun

# 清理（默认 Safe 档，会提示确认）
powershell -ExecutionPolicy Bypass -File .\cleanup-disk.ps1

# 注册每天凌晨 3 点自动清理
powershell -ExecutionPolicy Bypass -File .\schedule-cleanup.ps1 -Action Register
```

> **为什么要 `-ExecutionPolicy Bypass`**
> Windows 默认禁止运行未签名的 PowerShell 脚本。这个参数只对本次调用生效，不改系统设置。

---

## cleanup-disk.ps1

### 三个档位

| 档位 | 清理内容 | 后次构建 | 典型释放量 |
|---|---|---|---|
| **Safe** | 构建产物、Dart 缓存、Gradle 日志与加速缓存 | 速度不受影响 | 数 GB |
| **Standard** | 额外删旧版本 Gradle 缓存 | 稍慢 | 视情况 |
| **Deep** | 额外删依赖缓存（`modules-2`、`pub-cache`） | 需重新下载，较慢 | 2–3 GB |

日常用 **Safe** 就够。只有磁盘实在紧张时才用 Deep。

### 参数

```powershell
-Level Safe|Standard|Deep   # 档位，默认 Safe
-DryRun                     # 只预览，不删除
-Force                      # 跳过确认（定时任务用）
```

### 示例

```powershell
# 预览 Standard 档能清多少
.\cleanup-disk.ps1 -Level Standard -DryRun

# 静默执行 Deep 档
.\cleanup-disk.ps1 -Level Deep -Force
```

### 安全保证

脚本只删**可再生的**文件：

- 所有删除项都会在下次 `flutter build` 时自动重建
- 检测到 Dart/Java 进程运行时会先警告并询问
- 用 `-DryRun` 可以先看清单再决定
- 删不掉的项（被占用）会标黄并统计实际释放量

### 环境变量

脚本靠这两个变量定位路径，换机器时不用改代码：

```powershell
$env:SUIJIAN_ROOT = "D:\bbwork\src-link"      # 项目根目录
$env:SUIJIAN_ENV_ROOT = "D:\bbwork"            # 工具链根目录
```

不设置时：`SUIJIAN_ROOT` 取脚本的上一级目录，`SUIJIAN_ENV_ROOT` 默认 `D:\bbwork`。

---

## schedule-cleanup.ps1

用 Windows 任务计划程序做定时清理。

### 三个动作

```powershell
-Action Register     # 注册任务
-Action Status       # 查看状态
-Action Unregister   # 移除任务
```

### 三种频率

```powershell
-Preset Daily        # 每天（默认 03:00）
-Preset Weekly       # 每周日（默认 03:00）
-Preset Startup      # 每次登录
```

### 示例

```powershell
# 每周日晚上 10 点清理，Standard 档
.\schedule-cleanup.ps1 -Action Register -Preset Weekly -Level Standard -Time 22:00

# 查看任务状态
.\schedule-cleanup.ps1 -Action Status

# 移除任务
.\schedule-cleanup.ps1 -Action Unregister
```

### 任务特性

- **以当前用户身份运行**，不需要管理员权限
- **不因电池供电而跳过**（笔记本常见问题）
- **错过时间会补跑**（`StartWhenAvailable`）
- **超时限制 30 分钟**，避免卡死
- 任务名固定为 `SuiJian-DiskCleanup`，重复注册会覆盖

### 手动触发一次

```powershell
Start-ScheduledTask -TaskName SuiJian-DiskCleanup
```

或直接运行 `cleanup-disk.ps1`，效果相同。

---

## 空间占用参考

一个典型的 Flutter 项目在多次构建后：

| 目录 | 大小 | 能否删 |
|---|---|---|
| `项目/build` | 2–7 GB | ✓ 随时可删 |
| `项目/.dart_tool` | 0.5–5 GB | ✓ 随时可删，下次 `pub get` 重建 |
| `gradle/caches/build-cache-1` | 2–3 GB | ✓ 纯加速缓存 |
| `gradle/caches/modules-2` | 1–2 GB | ✓ 需重新下载依赖 |
| `pub-cache` | 0.7–1 GB | ✓ 需重新下载包 |
| `flutter-sdk` | 3.2 GB | ✗ 运行必需 |
| `android-sdk` | 3.3 GB | ✗ 编译必需 |

**前五项都能安全清理，合计约 6–18 GB。**

---

## 建议做法

**日常开发**

```powershell
# 每次构建完想立刻回收空间
.\cleanup-disk.ps1 -Level Safe -Force
```

**长期挂机**

注册每日任务即可，无需手动干预：

```powershell
.\schedule-cleanup.ps1 -Action Register -Preset Daily
```

**磁盘吃紧时**

```powershell
# 先看能清多少
.\cleanup-disk.ps1 -Level Deep -DryRun

# 确认后执行
.\cleanup-disk.ps1 -Level Deep
```

清完 Deep 档后第一次构建会比较久（要重新下载依赖），之后就恢复。
