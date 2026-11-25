#Requires -Version 5.1
<#
.SYNOPSIS
    加载「角色生日簿」的开发环境，并做完整性自检。

.DESCRIPTION
    每次打开新终端后，先运行本脚本再执行 flutter/dart 命令。

    它会：
      1. 设置所有必要的环境变量（含国内镜像）
      2. 检查 Flutter / Android SDK / Java 是否就绪
      3. 检查项目依赖与代码生成是否完成
      4. 报告发现的问题与修复建议

    与 setup-env.ps1 的区别：
      · setup-env.ps1 = 一次性安装
      · env.ps1       = 每次开发前加载

.PARAMETER Quiet
    只设置环境变量，不打印自检信息。

.EXAMPLE
    . .\scripts\env.ps1

.NOTES
    必须用「点号」调用（. .\scripts\env.ps1），
    否则环境变量只在子作用域内生效。
#>

[CmdletBinding()]
param(
    [switch]$Quiet
)

# ── 定位安装根目录 ────────────────────────────────────────────
# 优先读取 setup-env.ps1 生成的环境文件

$candidates = @(
    (Join-Path $env:USERPROFILE "sui-jian-env\.env.ps1"),
    (Join-Path (Split-Path $PSScriptRoot -Parent) "..\.env.ps1")
)

$envFile = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1

if ($envFile) {
    . $envFile
    if (-not $Quiet) {
        Write-Host "  已加载: $envFile" -ForegroundColor DarkGray
    }
} else {
    Write-Host "未找到环境配置文件（.env.ps1）。" -ForegroundColor Yellow
    Write-Host "请先运行一次性安装脚本：" -ForegroundColor Yellow
    Write-Host "   .\scripts\setup-env.ps1 -SourceRoot `"<项目路径>`"" -ForegroundColor Yellow
    return
}

if ($Quiet) { return }

# ── 自检 ─────────────────────────────────────────────────────

Write-Host ""
Write-Host "── 环境自检 ─────────────────────────────────────" -ForegroundColor Cyan

$issues = @()

# Flutter
if (Test-Path "$env:FLUTTER_ROOT\bin\flutter.bat") {
    $fv = (& "$env:FLUTTER_ROOT\bin\flutter.bat" --version 2>&1 | Select-String -Pattern '^Flutter' | Select-Object -First 1).Line
    Write-Host "  ✓ Flutter    $fv" -ForegroundColor Green
} else {
    Write-Host "  ✗ Flutter    未找到" -ForegroundColor Red
    $issues += "Flutter SDK 缺失，请重新运行 setup-env.ps1"
}

# Android SDK
$platforms = @()
if (Test-Path "$env:ANDROID_HOME\platforms") {
    $platforms = (Get-ChildItem "$env:ANDROID_HOME\platforms" -Directory).Name
}
if ($platforms.Count -gt 0) {
    Write-Host "  ✓ Android SDK  platforms: $($platforms -join ', ')" -ForegroundColor Green
} else {
    Write-Host "  ✗ Android SDK  未找到平台" -ForegroundColor Red
    $issues += "Android SDK 平台缺失"
}

# NDK
if (Test-Path "$env:ANDROID_HOME\ndk") {
    $ndk = (Get-ChildItem "$env:ANDROID_HOME\ndk" -Directory).Name -join ', '
    Write-Host "  ✓ NDK          $ndk" -ForegroundColor Green
} else {
    Write-Host "  ! NDK          未安装（首次构建会自动下载约 1 GB）" -ForegroundColor Yellow
}

# Java
if ($env:JAVA_HOME -and (Test-Path "$env:JAVA_HOME\bin\java.exe")) {
    $jv = (& "$env:JAVA_HOME\bin\java.exe" -version 2>&1 | Select-Object -First 1).ToString().Trim()
    Write-Host "  ✓ Java         $jv" -ForegroundColor Green
} else {
    Write-Host "  ✗ Java         未找到 JAVA_HOME" -ForegroundColor Red
    $issues += "JAVA_HOME 未设置或无效"
}

# 项目依赖
$projRoot = Split-Path $PSScriptRoot -Parent
if (Test-Path (Join-Path $projRoot "pubspec.yaml")) {
    if (Test-Path (Join-Path $projRoot ".dart_tool\package_config.json")) {
        Write-Host "  ✓ 依赖         已解析" -ForegroundColor Green
    } else {
        Write-Host "  ! 依赖         未解析，需要运行 flutter pub get" -ForegroundColor Yellow
        $issues += "依赖未解析：flutter pub get"
    }

    # 代码生成
    if (Test-Path (Join-Path $projRoot "lib\data\database\app_database.g.dart")) {
        Write-Host "  ✓ 代码生成     app_database.g.dart 已存在" -ForegroundColor Green
    } else {
        Write-Host "  ! 代码生成     未生成，需要运行 build_runner" -ForegroundColor Yellow
        $issues += "代码未生成：dart run build_runner build --force-jit"
    }
} else {
    Write-Host "  ! 当前目录不是项目根（未找到 pubspec.yaml）" -ForegroundColor Yellow
}

# ── 汇总 ─────────────────────────────────────────────────────

Write-Host "─────────────────────────────────────────────────" -ForegroundColor Cyan

if ($issues.Count -eq 0) {
    Write-Host "  环境就绪，可以开始开发" -ForegroundColor Green
} else {
    Write-Host ""
    Write-Host "  待处理：" -ForegroundColor Yellow
    foreach ($i in $issues) {
        Write-Host "    · $i" -ForegroundColor Yellow
    }
}

Write-Host ""

# ── 常用命令速查 ─────────────────────────────────────────────

Write-Host "常用命令：" -ForegroundColor DarkGray
Write-Host "  flutter pub get                                  # 解析依赖" -ForegroundColor DarkGray
Write-Host "  dart run build_runner build --force-jit          # 生成 drift 代码" -ForegroundColor DarkGray
Write-Host "  flutter test --no-test-assets                    # 跑单元测试" -ForegroundColor DarkGray
Write-Host "  flutter analyze                                  # 静态分析" -ForegroundColor DarkGray
Write-Host "  flutter build apk --debug                        # 打包调试版" -ForegroundColor DarkGray
Write-Host "  dart run scripts/verify_encryption.dart          # 验证加密方案" -ForegroundColor DarkGray
Write-Host ""
