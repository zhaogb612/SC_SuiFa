#Requires -Version 5.1
<#
.SYNOPSIS
    为「角色生日簿」项目一键搭建 Flutter + Android 开发环境。

.DESCRIPTION
    本项目在中国大陆网络环境下遇到过一系列问题，本脚本把它们逐一固化。

    ⚠️ 会下载约 2 GB 数据，耗时 10–30 分钟（视网络而定）。

    完成的工作：
      1. 检测/创建 ASCII 路径联接（规避 Gradle 对中文路径的解码缺陷）
      2. 下载并解压 Flutter SDK（默认走国内镜像）
      3. 下载 Android cmdline-tools（使用含经典 sdkmanager 的版本）
      4. 安装 Android SDK 平台、构建工具、NDK
      5. 生成 .env.ps1（供每次开发时加载环境变量）

.PARAMETER InstallRoot
    安装根目录，必须位于不含非 ASCII 字符的路径下。默认 $env:USERPROFILE\sui-jian-env

.PARAMETER SourceRoot
    源码目录（含 pubspec.yaml）。若含中文，脚本会自动建立 ASCII 联接。

.PARAMETER FlutterVersion
    Flutter 版本，默认 3.50.1（本项目验证通过）。

.PARAMETER NoMirror
    不使用国内镜像，直连官方源。

.EXAMPLE
    .\scripts\setup-env.ps1 -SourceRoot "D:\some\path\birthday-book"
#>

[CmdletBinding()]
param(
    [string]$InstallRoot = "$env:USERPROFILE\sui-jian-env",
    [string]$SourceRoot = "",
    [string]$FlutterVersion = "3.50.1",
    [switch]$NoMirror
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

# ═══════════════════════════════════════════════════════════════
#  常量
# ═══════════════════════════════════════════════════════════════

$MirrorFlutter = "https://storage.flutter-io.cn"
$MirrorPub = "https://pub.flutter-io.cn"

# 平台固定在 36。原因：SDK 37 的平台包在本环境异常
# （目录名为 android-37.0），且 Flutter 3.50 的部分插件尚不兼容。
# 详见 docs/10-验证手册.md 的「已知问题」。
$AndroidPlatform = "36"
$AndroidBuildTools = "36.0.0"
$NdkVersion = "28.2.13676358"

# cmdline-tools 必须用含经典 sdkmanager 的版本。
# 新版（16111833+）移除了经典 sdkmanager，只留有缺陷的 android CLI。
$CmdlineToolsBuild = "11076708"

# ═══════════════════════════════════════════════════════════════
#  辅助函数
# ═══════════════════════════════════════════════════════════════

function Write-Step {
    param([string]$Message)
    Write-Host ""
    Write-Host ">> $Message" -ForegroundColor Cyan
}

function Write-Ok {
    param([string]$Message)
    Write-Host "   [OK] $Message" -ForegroundColor Green
}

function Write-Warn2 {
    param([string]$Message)
    Write-Host "   [!]  $Message" -ForegroundColor Yellow
}

function Write-Err2 {
    param([string]$Message)
    Write-Host "   [X]  $Message" -ForegroundColor Red
}

function Test-AsciiPath {
    param([string]$Path)
    return -not ($Path -match '[^\x00-\x7F]')
}

function Invoke-Download {
    param(
        [string]$Url,
        [string]$OutFile,
        [string]$Label = ""
    )
    if ([string]::IsNullOrEmpty($Label)) { $Label = Split-Path $Url -Leaf }
    Write-Host "   downloading $Label ..." -NoNewline
    $sw = [Diagnostics.Stopwatch]::StartNew()
    try {
        Invoke-WebRequest -Uri $Url -OutFile $OutFile -TimeoutSec 3600 -UseBasicParsing
        $sw.Stop()
        $mb = (Get-Item $OutFile).Length / 1MB
        Write-Host (" {0:N1} MB / {1:N0}s" -f $mb, $sw.Elapsed.TotalSeconds) -ForegroundColor Green
    } catch {
        $sw.Stop()
        Write-Host " FAILED" -ForegroundColor Red
        throw "Download failed: $Url / $($_.Exception.Message)"
    }
}

# ═══════════════════════════════════════════════════════════════
#  步骤 0：路径检查
# ═══════════════════════════════════════════════════════════════

Write-Host ""
Write-Host "===========================================================" -ForegroundColor Cyan
Write-Host "  birthday-book - dev environment setup" -ForegroundColor Cyan
Write-Host "===========================================================" -ForegroundColor Cyan

Write-Step "check paths"

if (-not (Test-AsciiPath $InstallRoot)) {
    Write-Err2 "InstallRoot contains non-ASCII characters: $InstallRoot"
    Write-Host "   Gradle cannot handle Chinese paths (gets garbled)." -ForegroundColor Yellow
    Write-Host "   Use a pure-English path such as C:\sui-jian-env" -ForegroundColor Yellow
    exit 1
}
Write-Ok "InstallRoot: $InstallRoot"

$FlutterHome = Join-Path $InstallRoot "flutter-home"
$AndroidSdk = Join-Path $InstallRoot "android-sdk"
$FlutterRoot = Join-Path $InstallRoot "flutter-sdk\flutter"

$dirs = @(
    $InstallRoot,
    (Join-Path $InstallRoot "flutter-sdk"),
    $AndroidSdk,
    (Join-Path $InstallRoot "tmp"),
    $FlutterHome,
    (Join-Path $FlutterHome "AppData\Roaming"),
    (Join-Path $FlutterHome "AppData\Local"),
    (Join-Path $FlutterHome "pub-cache"),
    (Join-Path $FlutterHome "gradle"),
    (Join-Path $FlutterHome ".android")
)
foreach ($d in $dirs) {
    if (-not (Test-Path $d)) { New-Item -ItemType Directory -Force -Path $d | Out-Null }
}
Write-Ok "directory structure ready"

# ═══════════════════════════════════════════════════════════════
#  步骤 1：源码路径联接
# ═══════════════════════════════════════════════════════════════

$EffectiveSource = $SourceRoot

if ($SourceRoot -ne "") {
    Write-Step "source path"

    if (-not (Test-Path $SourceRoot)) {
        Write-Err2 "SourceRoot not found: $SourceRoot"
        exit 1
    }

    if (Test-AsciiPath $SourceRoot) {
        Write-Ok "already ASCII, no junction needed"
    } else {
        $linkName = Join-Path $InstallRoot "src-link"
        if (Test-Path $linkName) {
            Write-Ok "junction exists: $linkName"
        } else {
            cmd /c mklink /J "$linkName" "$SourceRoot" 2>&1 | Out-Null
            if (Test-Path $linkName) {
                Write-Ok "junction created: $linkName"
            } else {
                Write-Err2 "junction creation failed (may need admin rights)"
                exit 1
            }
        }
        # junction 直接指向 SourceRoot 本身，无需再拼项目名
        $EffectiveSource = $linkName
        Write-Ok "Gradle will access via: $EffectiveSource"
    }

    # 写 local.properties（Gradle 从这里读 SDK 路径）
    $lpDir = Join-Path $EffectiveSource "android"
    if (Test-Path $lpDir) {
        $lp = Join-Path $lpDir "local.properties"
        $lines = @(
            "flutter.sdk=$($FlutterRoot -replace '\\','\\')",
            "sdk.dir=$($AndroidSdk -replace '\\','\\')"
        )
        ($lines -join "`r`n") | Out-File -FilePath $lp -Encoding ascii
        Write-Ok "local.properties written"
    }
}

# ═══════════════════════════════════════════════════════════════
#  步骤 2：Flutter SDK
# ═══════════════════════════════════════════════════════════════

Write-Step "Flutter SDK $FlutterVersion"

$FlutterBin = Join-Path $FlutterRoot "bin\flutter.bat"

if (Test-Path $FlutterBin) {
    Write-Ok "already installed"
} else {
    $zipName = "flutter_windows_$FlutterVersion-stable.zip"
    $zipPath = Join-Path $InstallRoot $zipName
    if ($NoMirror) {
        $baseUrl = "https://storage.googleapis.com/flutter_infra_release/releases"
    } else {
        $baseUrl = "$MirrorFlutter/flutter_infra_release/releases"
    }
    $url = "$baseUrl/stable/windows/$zipName"

    Write-Host "   source: $url" -ForegroundColor DarkGray
    Invoke-Download -Url $url -OutFile $zipPath -Label "Flutter SDK"

    Write-Host "   extracting ..." -NoNewline
    $sw = [Diagnostics.Stopwatch]::StartNew()
    Expand-Archive -Path $zipPath -DestinationPath (Join-Path $InstallRoot "flutter-sdk") -Force
    $sw.Stop()
    Write-Host (" {0:N0}s" -f $sw.Elapsed.TotalSeconds) -ForegroundColor Green

    Remove-Item $zipPath -Force -ErrorAction SilentlyContinue
    Write-Ok "Flutter SDK ready"
}

# ═══════════════════════════════════════════════════════════════
#  步骤 3：Android cmdline-tools
# ═══════════════════════════════════════════════════════════════

Write-Step "Android cmdline-tools"

$CmdlineToolsDir = Join-Path $AndroidSdk "cmdline-tools\latest"
$SdkManager = Join-Path $CmdlineToolsDir "bin\sdkmanager.bat"

if (Test-Path $SdkManager) {
    Write-Ok "already installed"
} else {
    $zipUrl = "https://dl.google.com/android/repository/commandlinetools-win-${CmdlineToolsBuild}_latest.zip"
    $zipPath = Join-Path $InstallRoot "tmp\cmdline-tools.zip"

    Invoke-Download -Url $zipUrl -OutFile $zipPath -Label "cmdline-tools"

    Write-Host "   extracting ..." -NoNewline
    $tmpEx = Join-Path $InstallRoot "tmp\cmdtools"
    if (Test-Path $tmpEx) { Remove-Item $tmpEx -Recurse -Force }
    Expand-Archive -Path $zipPath -DestinationPath $tmpEx -Force
    Write-Host " done" -ForegroundColor Green

    # Android 要求路径为 <sdk>/cmdline-tools/latest
    New-Item -ItemType Directory -Force -Path (Split-Path $CmdlineToolsDir) | Out-Null
    Move-Item (Join-Path $tmpEx "cmdline-tools") $CmdlineToolsDir
    Remove-Item $zipPath -Force -ErrorAction SilentlyContinue
    Remove-Item $tmpEx -Recurse -Force -ErrorAction SilentlyContinue

    Write-Ok "cmdline-tools ready"
}

# ═══════════════════════════════════════════════════════════════
#  步骤 4：Android SDK 组件
# ═══════════════════════════════════════════════════════════════

Write-Step "Android SDK components"

$env:ANDROID_HOME = $AndroidSdk
$env:ANDROID_SDK_ROOT = $AndroidSdk
if (-not $env:JAVA_HOME) {
    $env:JAVA_HOME = "C:\Program Files\Java\jdk-21.0.11"
}

$components = @(
    "platform-tools",
    "platforms;android-$AndroidPlatform",
    "build-tools;$AndroidBuildTools",
    "ndk;$NdkVersion"
)

foreach ($c in $components) {
        Write-Host "   $c ..." -NoNewline
    # sdkmanager 会把无害警告写入 stderr（如 XML 版本提示），
    # 在 ErrorActionPreference=Stop 时会被当作终止错误。
    # 因此临时放宽为 SilentlyContinue，并显式检查退出码。
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = "SilentlyContinue"
    & $SdkManager $c *>&1 | Out-Null
    $sdkExit = $LASTEXITCODE
    $ErrorActionPreference = $prevEap
    if ($sdkExit -ne 0) { Write-Warn2 "exit $sdkExit (may be harmless)" } else { Write-Host " ok" -ForegroundColor Green }
}

Write-Host "   accepting licenses ..." -NoNewline
$yes = ("y`n" * 30)
$ErrorActionPreference = "SilentlyContinue"; $yes | & $SdkManager --licenses *>&1 | Out-Null; $ErrorActionPreference = "Stop"
Write-Host " ok" -ForegroundColor Green

Write-Ok "Android SDK ready"

# ═══════════════════════════════════════════════════════════════
#  步骤 5：生成环境变量脚本
# ═══════════════════════════════════════════════════════════════
#
#  关键实现说明：
#  使用 single-quoted here-string（'@ ... '@）构建模板，
#  其中所有内容都是字面量，不会发生变量插值或转义，
#  因此可以安全包含 $env:XXX 与反斜杠路径。
#  之后用 .Replace() 替换占位符。
# ═══════════════════════════════════════════════════════════════

Write-Step "generate environment script"

# 模板单独存放于 scripts/templates/env.ps1.template。
# 不从脚本内嵌 here-string：PowerShell 5.1 在单引号 here-string 中
# 遇到 "xxx.ps1" 这类文本时可能误判为需要闭合结构，导致解析失败。
$templatePath = Join-Path $PSScriptRoot "templates\env.ps1.template"

if (-not (Test-Path $templatePath)) {
    Write-Err2 "template not found: $templatePath"
    exit 1
}

$template = [System.IO.File]::ReadAllText($templatePath, [System.Text.Encoding]::UTF8)

# 若不用镜像，把两行镜像配置清空
if ($NoMirror) {
    $template = $template.Replace('$env:PUB_HOSTED_URL = "__PUB_MIRROR__"', '# (mirrors disabled)')
    $template = $template.Replace('$env:FLUTTER_STORAGE_BASE_URL = "__FLUTTER_MIRROR__"', '')
}

$envScript = Join-Path $InstallRoot ".env.ps1"
$content = $template
$content = $content.Replace('__INSTALL_ROOT__', $InstallRoot)
$content = $content.Replace('__FLUTTER_ROOT__', $FlutterRoot)
$content = $content.Replace('__ANDROID_SDK__', $AndroidSdk)
$content = $content.Replace('__JAVA_HOME__', $env:JAVA_HOME)
$content = $content.Replace('__ANDROID_USER_HOME__', (Join-Path $FlutterHome ".android"))
$content = $content.Replace('__APPDATA__', (Join-Path $FlutterHome "AppData\Roaming"))
$content = $content.Replace('__LOCALAPPDATA__', (Join-Path $FlutterHome "AppData\Local"))
$content = $content.Replace('__TEMP__', (Join-Path $InstallRoot "tmp"))
$content = $content.Replace('__PUB_CACHE__', (Join-Path $FlutterHome "pub-cache"))
$content = $content.Replace('__GRADLE_HOME__', (Join-Path $FlutterHome "gradle"))
$content = $content.Replace('__PUB_MIRROR__', $MirrorPub)
$content = $content.Replace('__FLUTTER_MIRROR__', $MirrorFlutter)

# 必须写入 UTF-8 BOM：
# PowerShell 5.1 读取无 BOM 的 UTF-8 文件时按系统 ANSI 解码，
# 中文会变乱码并可能撕裂字符串引号配对，导致脚本无法执行。
[System.IO.File]::WriteAllText($envScript, $content, [System.Text.UTF8Encoding]::new($true))
Write-Ok "generated: $envScript"

# ═══════════════════════════════════════════════════════════════
#  完成
# ═══════════════════════════════════════════════════════════════

Write-Host ""
Write-Host "===========================================================" -ForegroundColor Green
Write-Host "  setup complete" -ForegroundColor Green
Write-Host "===========================================================" -ForegroundColor Green
Write-Host ""
Write-Host "Next steps:" -ForegroundColor Cyan
Write-Host ""
Write-Host "  1. Load environment:" -ForegroundColor White
Write-Host "       Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass"
Write-Host "       . $envScript"
Write-Host ""
Write-Host "  2. Build:" -ForegroundColor White
if ($EffectiveSource -ne "") {
    Write-Host "       cd $EffectiveSource"
} else {
    Write-Host "       cd <project dir>"
}
Write-Host "       flutter pub get"
Write-Host "       dart run build_runner build --force-jit"
Write-Host "       flutter test --no-test-assets"
Write-Host "       flutter build apk --debug"
Write-Host ""
Write-Host "  3. Verify encryption (decides the encrypted-diary approach):" -ForegroundColor White
Write-Host "       dart run scripts/verify_encryption.dart"
Write-Host ""
Write-Warn2 "First build downloads ~4 GB of Gradle deps; expect 10-15 min"
Write-Warn2 "See docs/10-验证手册.md for details"
Write-Host ""

