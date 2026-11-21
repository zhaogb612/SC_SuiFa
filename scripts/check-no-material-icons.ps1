#!/usr/bin/env pwsh
<#
.SYNOPSIS
    检查源码中是否违规使用了 Material 图标或 emoji。

.DESCRIPTION
    本项目要求「所有图标使用 SVG，不使用 emoji」。
    静态分析器无法表达这一约束，因此用脚本在 CI 中强制检查。

    检查项：
      1. 是否出现 Icon(Icons.xxx)
      2. 是否出现 emoji 字符
      3. 是否硬编码颜色 Color(0x...)
      4. 是否硬编码 Colors.xxx

.PARAMETER Path
    要扫描的目录，默认为 lib/

.EXAMPLE
    pwsh -File scripts/check-no-material-icons.ps1
#>

[CmdletBinding()]
param(
    [string]$Path = "lib"
)

$ErrorActionPreference = "Stop"
$exitCode = 0

if (-not (Test-Path $Path)) {
    Write-Host "目录不存在: $Path" -ForegroundColor Red
    exit 2
}

$dartFiles = Get-ChildItem -Path $Path -Recurse -Filter "*.dart" -File |
    Where-Object { $_.Name -notlike "*.g.dart" }

if ($dartFiles.Count -eq 0) {
    Write-Host "未找到 Dart 文件（可能尚未实现业务代码）。" -ForegroundColor Yellow
    exit 0
}

Write-Host "扫描 $($dartFiles.Count) 个 Dart 文件..." -ForegroundColor Cyan

# 判断某行是否为注释行（行注释、文档注释、或位于块注释内）。
# 注释中出现的示例代码与符号不应被视为违规。
function Test-IsCommentLine {
    param([string]$Line)
    $t = $Line.Trim()
    return $t.StartsWith('//') -or $t.StartsWith('///') -or
           $t.StartsWith('*') -or $t.StartsWith('/*')
}

# ── 检查 1：Material 字体图标 ────────────────────────────────
$materialIconHits = $dartFiles |
    Select-String -Pattern '\bIcon\s*\(\s*Icons\.' -AllMatches |
    Where-Object { -not (Test-IsCommentLine $_.Line) }

if ($materialIconHits) {
    Write-Host "`n[失败] 发现 Material 字体图标（应改用 AppIcon + SVG）:" -ForegroundColor Red
    foreach ($hit in $materialIconHits) {
        Write-Host "  $($hit.Path):$($hit.LineNumber)  $($hit.Line.Trim())" -ForegroundColor Red
    }
    $exitCode = 1
}

# ── 检查 2：emoji ────────────────────────────────────────────
# 匹配常见 emoji 区段：
#   U+1F300-1F9FF  杂项符号与象形
#   U+2600-27BF    杂项符号与装饰符号
#   U+1F000-1F02F  麻将/多米诺
#   U+FE0F         变体选择符（emoji 呈现）
$emojiPattern = '[\uD83C\uD83D\uD83E][\uDC00-\uDFFF]|[\u2600-\u27BF]|\uFE0F'

$emojiHits = $dartFiles |
    Select-String -Pattern $emojiPattern -AllMatches |
    Where-Object { -not (Test-IsCommentLine $_.Line) }

if ($emojiHits) {
    Write-Host "`n[失败] 发现 emoji 字符（项目禁止使用 emoji）:" -ForegroundColor Red
    foreach ($hit in $emojiHits) {
        Write-Host "  $($hit.Path):$($hit.LineNumber)  $($hit.Line.Trim())" -ForegroundColor Red
    }
    $exitCode = 1
}

# ── 检查 3：硬编码颜色 ───────────────────────────────────────
# 设计令牌文件本身允许定义颜色，需排除。
$allowedColorFiles = @(
    "app_colors.dart"
)

$colorHits = $dartFiles |
    Where-Object { $allowedColorFiles -notcontains $_.Name } |
    Select-String -Pattern 'Color\s*\(\s*0x' |
    Where-Object { -not (Test-IsCommentLine $_.Line) }

if ($colorHits) {
    Write-Host "`n[失败] 发现硬编码颜色值（应改用 AppColors）:" -ForegroundColor Red
    foreach ($hit in $colorHits) {
        Write-Host "  $($hit.Path):$($hit.LineNumber)  $($hit.Line.Trim())" -ForegroundColor Red
    }
    $exitCode = 1
}

# ── 检查 4：Colors.xxx ───────────────────────────────────────
$allowedColorsUsage = @(
    "app_colors.dart",
    "app_theme.dart",
    "app_router.dart"
)

$colorsHits = $dartFiles |
    Where-Object { $allowedColorsUsage -notcontains $_.Name } |
    Select-String -Pattern '\bColors\.(red|blue|green|yellow|orange|purple|pink|teal|indigo|cyan|amber|lime|brown|grey|black|white)' |
    Where-Object { -not (Test-IsCommentLine $_.Line) }

if ($colorsHits) {
    Write-Host "`n[失败] 发现 Colors.xxx 用法（应改用 AppColors）:" -ForegroundColor Red
    foreach ($hit in $colorsHits) {
        Write-Host "  $($hit.Path):$($hit.LineNumber)  $($hit.Line.Trim())" -ForegroundColor Red
    }
    $exitCode = 1
}

# ── 结果 ─────────────────────────────────────────────────────
if ($exitCode -eq 0) {
    Write-Host "`n[通过] 设计规范检查全部通过。" -ForegroundColor Green
} else {
    Write-Host "`n请修复以上问题后重试。规范见 docs/07-UI设计规范.md" -ForegroundColor Yellow
}

exit $exitCode
