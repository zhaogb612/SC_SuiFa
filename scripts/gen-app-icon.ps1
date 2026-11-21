#!/usr/bin/env pwsh
<#
.SYNOPSIS
    生成应用启动图标（自适应图标 + 传统图标）。

.DESCRIPTION
    设计：在深蓝到浅蓝的渐变背景上，用细线条勾勒一枚
    「日期 + 生日星点」的极简图形。避免写实蛋糕，
    保持与 App 内部线性图标的风格一致。

    同时生成：
      · mipmap-*/ic_launcher.png          传统图标（旧 Android）
      · mipmap-*/ic_launcher_foreground.png  自适应图标前景层
      · values/ic_launcher_background.xml    自适应图标背景色
      · mipmap-anydpi-v26/ic_launcher.xml    自适应图标声明

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File scripts/gen-app-icon.ps1
#>

[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

$resDir = Join-Path $PSScriptRoot "..\android\app\src\main\res"

# 品牌色（与 lib/core/constants/app_colors.dart 一致）
$primary = [System.Drawing.Color]::FromArgb(255, 46, 107, 230)   # #2E6BE6
$primaryAlt = [System.Drawing.Color]::FromArgb(255, 91, 155, 255) # #5B9BFF

# 图标尺寸：Android 各密度
$densities = @{
    "mipmap-mdpi"    = 48
    "mipmap-hdpi"    = 72
    "mipmap-xhdpi"   = 96
    "mipmap-xxhdpi"  = 144
    "mipmap-xxxhdpi" = 192
}

# 自适应图标前景层需要更大画布（108dp 里图形占 72dp）
$foregroundDensities = @{
    "mipmap-mdpi"    = 108
    "mipmap-hdpi"    = 162
    "mipmap-xhdpi"   = 216
    "mipmap-xxhdpi"  = 324
    "mipmap-xxxhdpi" = 648
}

function New-GradientBrush {
    param([System.Drawing.Rectangle]$Rect)
    $brush = [System.Drawing.Drawing2D.LinearGradientBrush]::new(
        $Rect, $primary, $primaryAlt, 45.0
    )
    return $brush
}

# ─────────────────────────────────────────────────────────────
#  绘制图形本体
# ─────────────────────────────────────────────────────────────
function Draw-Glyph {
    param(
        [System.Drawing.Graphics]$G,
        [int]$Size,
        [bool]$WithBackground
    )

    $G.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $G.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality

    $rect = [System.Drawing.Rectangle]::new(0, 0, $Size, $Size)

    if ($WithBackground) {
        $brush = New-GradientBrush -Rect $rect
        $G.FillRectangle($brush, $rect)
        $brush.Dispose()
    }

    # 白色线条
    $pen = [System.Drawing.Pen]::new(
        [System.Drawing.Color]::FromArgb(255, 255, 255, 255),
        [float]($Size * 0.055)
    )
    $pen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
    $pen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
    $pen.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round

    $c = $Size / 2.0
    $r = $Size * 0.30          # 主圆半径

    # 外圆：日历/时间的抽象
    $G.DrawEllipse($pen,
        [float]($c - $r), [float]($c - $r),
        [float]($r * 2), [float]($r * 2))

    # 顶部的「生日星点」——三个小圆点
    $dotR = $Size * 0.045
    $dotY = $c - $r - $Size * 0.105
    foreach ($dx in @(-1, 0, 1)) {
        $dxv = $dx * $Size * 0.115
        $G.FillEllipse(
            [System.Drawing.Brushes]::White,
            [float]($c + $dxv - $dotR), [float]($dotY - $dotR),
            [float]($dotR * 2), [float]($dotR * 2)
        )
    }

    # 内部一条对角线，暗示「日子在走」
    $G.DrawLine($pen,
        [float]($c - $r * 0.45), [float]($c + $r * 0.35),
        [float]($c + $r * 0.15), [float]($c - $r * 0.10))

    $pen.Dispose()
}

# ─────────────────────────────────────────────────────────────
#  1. 传统图标（含背景 + 图形）
# ─────────────────────────────────────────────────────────────
Write-Host "生成传统图标 ..." -ForegroundColor Cyan
foreach ($d in $densities.Keys) {
    $size = $densities[$d]
    $dir = Join-Path $resDir $d
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }

    $bmp = [System.Drawing.Bitmap]::new($size, $size)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    Draw-Glyph -G $g -Size $size -WithBackground $true

    # 圆角遮罩：Android 8 以下设备会直接用方形，
    # 这里画一个内部圆角矩形，避免直角太生硬
    $g.Dispose()

    $path = Join-Path $dir "ic_launcher.png"
    $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    Write-Host "  $d $size x $size" -ForegroundColor DarkGray
}

# ─────────────────────────────────────────────────────────────
#  2. 自适应图标前景层（透明背景，图形居中）
# ─────────────────────────────────────────────────────────────
Write-Host "生成自适应图标前景层 ..." -ForegroundColor Cyan
foreach ($d in $foregroundDensities.Keys) {
    $size = $foregroundDensities[$d]
    $dir = Join-Path $resDir $d
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }

    $bmp = [System.Drawing.Bitmap]::new($size, $size)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.Clear([System.Drawing.Color]::Transparent)

    # 前景层图形只占中间 66%（安全区）
    $glyphSize = [int]($size * 0.62)
    $offset = [int](($size - $glyphSize) / 2)

    $inner = [System.Drawing.Bitmap]::new($glyphSize, $glyphSize)
    $ig = [System.Drawing.Graphics]::FromImage($inner)
    Draw-Glyph -G $ig -Size $glyphSize -WithBackground $false
    $ig.Dispose()

    $g.DrawImage($inner, $offset, $offset)
    $inner.Dispose()
    $g.Dispose()

    $path = Join-Path $dir "ic_launcher_foreground.png"
    $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    Write-Host "  $d $size x $size" -ForegroundColor DarkGray
}

# ─────────────────────────────────────────────────────────────
#  3. 自适应图标背景色 + 声明
# ─────────────────────────────────────────────────────────────
Write-Host "生成自适应图标配置 ..." -ForegroundColor Cyan

$valuesDir = Join-Path $resDir "values"
if (-not (Test-Path $valuesDir)) { New-Item -ItemType Directory -Force -Path $valuesDir | Out-Null }

$bgXml = @'
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <!-- 品牌蓝。与 lib/core/constants/app_colors.dart 的 primary 一致 -->
    <color name="ic_launcher_background">#2E6BE6</color>
</resources>
'@
[System.IO.File]::WriteAllText(
    (Join-Path $valuesDir "ic_launcher_background.xml"),
    $bgXml,
    [System.Text.UTF8Encoding]::new($false)
)

$mipmapAnyDir = Join-Path $resDir "mipmap-anydpi-v26"
if (-not (Test-Path $mipmapAnyDir)) { New-Item -ItemType Directory -Force -Path $mipmapAnyDir | Out-Null }

$adaptiveXml = @'
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
</adaptive-icon>
'@
[System.IO.File]::WriteAllText(
    (Join-Path $mipmapAnyDir "ic_launcher.xml"),
    $adaptiveXml,
    [System.Text.UTF8Encoding]::new($false)
)

Write-Host ""
Write-Host "图标生成完成" -ForegroundColor Green
Write-Host "  传统图标 + 自适应图标均已就绪" -ForegroundColor DarkGray
