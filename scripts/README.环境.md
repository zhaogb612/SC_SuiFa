# 环境搭建说明

> 本目录的脚本用于**快速搭建**与**日常加载**开发环境。
> 它们固化了本项目在中国大陆网络环境下踩过的所有坑。

---

## 快速开始

### 首次搭建

```powershell
# 若提示「未对文件进行数字签名」，先执行：
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass

# 一次性搭建（下载约 2 GB，耗时 10-30 分钟）
.\scripts\setup-env.ps1 -SourceRoot "D:\你的项目路径\birthday-book"
```

### 每次开发

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
. $env:USERPROFILE\sui-jian-env\.env.ps1        # 加载环境变量
```

或者直接用自检脚本（推荐，会同时报告环境状态）：

```powershell
. .\scripts\env.ps1
```

---

## 脚本说明

| 脚本 | 用途 | 何时运行 |
|---|---|---|
| `setup-env.ps1` | 一次性安装 Flutter + Android SDK | 首次 / 重装 |
| `env.ps1` | 加载环境变量并自检 | **每次**开新终端 |
| `templates/env.ps1.template` | 环境变量文件模板 | 由 setup 脚本使用 |

### setup-env.ps1

```powershell
.\scripts\setup-env.ps1 [-InstallRoot <路径>] [-SourceRoot <项目路径>] [-FlutterVersion <版本>] [-NoMirror]
```

| 参数 | 默认值 | 说明 |
|---|---|---|
| `-InstallRoot` | `$env:USERPROFILE\sui-jian-env` | 安装根目录。**必须纯 ASCII** |
| `-SourceRoot` | 空 | 项目路径。若含中文会自动建联接 |
| `-FlutterVersion` | `3.50.1` | 已验证通过的版本 |
| `-NoMirror` | 关 | 不使用国内镜像 |

**幂等性**：已安装的部分会自动跳过，可安全重复运行。

### env.ps1

```powershell
. .\scripts\env.ps1 [-Quiet]
```

必须用**点号**调用（`. .\scripts\env.ps1`），否则环境变量只在子作用域生效。

---

## 已固化的环境问题

以下每一项都是实际踩过的坑，脚本已内置对策。

### 1. 中文路径导致 Gradle 崩溃

**现象**：
```
Included build 'D:\æ²å°612\work\flutter-sdk\...' does not exist
```

**原因**：Gradle 以平台默认编码读取 `local.properties`，
中文路径的 UTF-8 字节被按 Latin-1 解码（`沙尘` → `æ²å°`）。

**对策**：`setup-env.ps1` 检测到非 ASCII 路径时，
自动创建目录联接 `$env:USERPROFILE\sui-jian-env\src-link`，让 Gradle 走 ASCII 路径。

### 2. PowerShell 5.1 读取无 BOM 脚本变乱码

**现象**：脚本中文变乱码，引号配对被撕裂，报「无法将 else 项识别为 cmdlet」。

**原因**：PowerShell 5.1 读取无 BOM 的 UTF-8 文件时按系统 ANSI（GBK）解码。

**对策**：所有 `.ps1` 文件以 **UTF-8 with BOM** 保存。

> 这是本项目最容易踩的坑之一。若你自行修改脚本，
> 请确保编辑器保存为「UTF-8 with BOM」，而非「UTF-8」。

### 3. Gradle 发行版下载极慢

**现象**：`services.gradle.org` 下 229 MB 的 Gradle，速度 0.04 MB/s。

**对策**：`android/gradle/wrapper/gradle-wrapper.properties` 已指向
`https://mirrors.cloud.tencent.com/gradle/`（实测 30 MB/s）。

### 4. gradlePluginPortal 的 CDN 挂起

**现象**：连接建立但无数据传输，构建永久卡住。

**原因**：`plugins.gradle.org` 走 Cloudflare CDN，国内访问不稳定。

**对策**：`android/settings.gradle.kts` 中**移除** `gradlePluginPortal()`，
改用阿里云 Maven 镜像（同样提供这些插件）。

### 5. Flutter 引擎制品下载挂起

**现象**：构建卡在
`https://storage.googleapis.com/download.flutter.io/...`

**原因**：Flutter 的 Gradle 插件从该地址下载引擎 jar（每架构约 180 MB），
国内无法访问。这个地址**不受** `FLUTTER_STORAGE_BASE_URL` 的常见设置方式影响——
它在 `FlutterPlugin.kt` 中被读取，必须确保传入 Gradle daemon。

**对策**：`android/gradle.properties` 中通过
`org.gradle.jvmargs=...-DFLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn`
显式注入。

### 6. 新版 sdkmanager 不可用

**现象**：`Failed to create bin dir / 拒绝访问`。

**原因**：`cmdline-tools` 16111833 及以后移除了经典 `sdkmanager`，
只保留 `android` CLI，而它在部分环境有架构误判缺陷。

**对策**：`setup-env.ps1` 固定下载 `11076708` 版本（含经典 `sdkmanager 12.0`）。

### 7. Android SDK 37 平台包异常

**现象**：`android-37.0` 目录，且 `Pkg.Desc=Android SDK Platform 17`。

**对策**：`setup-env.ps1` 固定使用 **SDK 36**；
`android/app/build.gradle.kts` 中显式写 `compileSdk = 37`（对应已装平台），
并关闭对 37 的强依赖。

> 若你所在环境能正常安装 SDK 37，可自行调整。

### 8. `.android` 目录不可写

**现象**：`java.nio.file.AccessDeniedException: ...\.android\debug.keystore.lock`

**对策**：`env.ps1` 设置 `ANDROID_USER_HOME` 指向工作区内可写目录。

### 9. build_runner 的 AOT 编译失败

**现象**：`Unable to read file: ...\program.dill`

**对策**：使用 `--force-jit` 参数：
```powershell
dart run build_runner build --force-jit
```

### 10. flutter test 被着色器编译阻断

**现象**：`ShaderCompilerException: ink_sparkle.frag` 崩溃。

**原因**：Flutter 3.50 自带的 `material_ui` 包着色器在部分环境编译失败。

**对策**：加 `--no-test-assets` 跳过资源打包：
```powershell
flutter test --no-test-assets
```

---

## 常见任务

### 构建 APK

```powershell
. $env:USERPROFILE\sui-jian-env\.env.ps1
cd $env:USERPROFILE\sui-jian-env\src-link

# 调试版（约 173 MB，含全架构与调试符号）
flutter build apk --debug

# 发布版，按架构拆分（每个约 20-25 MB）
flutter build apk --release --split-per-abi
```

### 运行测试

```powershell
flutter test --no-test-assets
```

### 验证加密方案

```powershell
dart run scripts/verify_encryption.dart
```

### 生成 drift 代码

```powershell
dart run build_runner build --force-jit
```

---

## 故障排查

### `flutter` 命令找不到

环境变量未加载。执行：
```powershell
. $env:USERPROFILE\sui-jian-env\.env.ps1
```

### 提示「未对文件进行数字签名」

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
```

这是**进程级**设置，关闭终端即失效，不会影响系统安全策略。

### 构建卡住无输出

用 `--verbose` 看真实进展：
```powershell
flutter build apk --debug --verbose
```

Gradle 的下载日志在 `.dart_tool/` 或
`flutter-home/gradle/daemon/` 下。

### 想彻底重来

```powershell
Remove-Item $env:USERPROFILE\sui-jian-env -Recurse -Force
.\scripts\setup-env.ps1 -SourceRoot "你的项目路径"
```

> ⚠️ 会删除 pub cache 与 Gradle 缓存，下次构建需重新下载约 4 GB。

---

## 手动配置参考

如果你不想用脚本，以下是本项目验证通过的关键配置。

### 环境变量

```powershell
$env:FLUTTER_ROOT = "$env:USERPROFILE\sui-jian-env\flutter-sdk\flutter"
$env:ANDROID_HOME = "$env:USERPROFILE\sui-jian-env\android-sdk"
$env:JAVA_HOME = "C:\Program Files\Java\jdk-21.0.11"  # 需 JDK 17+
$env:ANDROID_USER_HOME = "$env:USERPROFILE\sui-jian-env\flutter-home\.android"
$env:PUB_HOSTED_URL = "https://pub.flutter-io.cn"
$env:FLUTTER_STORAGE_BASE_URL = "https://storage.flutter-io.cn"
$env:GRADLE_USER_HOME = "$env:USERPROFILE\sui-jian-env\flutter-home\gradle"
$env:PATH = "$env:FLUTTER_ROOT\bin;$env:ANDROID_HOME\platform-tools;$env:PATH"
```

### 必需的 Android 组件

| 组件 | 版本 |
|---|---|
| platform-tools | 最新 |
| platforms | android-36 |
| build-tools | 36.0.0 |
| ndk | 28.2.13676358 |

### 验证清单

全部通过说明环境正确：

```powershell
flutter doctor -v          # Flutter / Android toolchain 应为 √
flutter pub get            # 应成功
dart run build_runner build --force-jit    # 应产出 app_database.g.dart
flutter test --no-test-assets              # 应全绿
flutter build apk --debug                  # 应产出 APK
```

---

## 关于网络环境

本脚本默认启用国内镜像。若你在海外或网络通畅：

```powershell
.\scripts\setup-env.ps1 -SourceRoot "..." -NoMirror
```

但请注意，`android/settings.gradle.kts` 与
`android/gradle/wrapper/gradle-wrapper.properties` 中的镜像配置
是写死在仓库里的，需要手动改回官方源。
