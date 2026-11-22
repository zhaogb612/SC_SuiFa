#!/usr/bin/env pwsh
<#
.SYNOPSIS
    生成应用启动图标：蛋糕图案。

.DESCRIPTION
    设计说明：
      · 图形取自 assets/icons/cake.svg 的线性蛋糕造型
        （盘子 + 蛋糕体 + 波浪奶油 + 三根蜡烛 + 火苗）
      · 蓝色渐变底 + 白色线条，与 App 内部图标风格一致
      · 用矢量坐标绘制，各密度视觉一致

    生成内容：
      · mipmap-*/ic_launcher.png            传统图标（旧 Android）
      · mipmap-*/ic_launcher_foreground.png 自适应图标前景层
      · values/ic_launcher_background.xml   自适应图标背景色
      · mipmap-anydpi-v26/ic_launcher.xml   自适应图标声明

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File scripts/gen-app-icon.ps1
#>

[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

$resDir = Join-Path $PSScriptRoot "..\android\app\src\main\res"

# 品牌色
$primary = [System.Drawing.Color]::FromArgb(255, 43, 98, 217)   # #2B62D9
$primaryAlt = [System.Drawing.Color]::FromArgb(255, 78, 139, 245) # #4E8BF5

$densities = @{
    "mipmap-mdpi"    = 48
    "mipmap-hdpi"    = 72
    "mipmap-xhdpi"   = 96
    "mipmap-xxhdpi"  = 144
    "mipmap-xxxhdpi" = 192
}

$foregroundDensities = @{
    "mipmap-mdpi"    = 108
    "mipmap-hdpi"    = 162
    "mipmap-xhdpi"   = 216
    "mipmap-xxhdpi"  = 324
    "mipmap-xxxhdpi" = 648
}

# ─────────────────────────────────────────────────────────────
#  SVG 坐标 → 画布坐标
# ─────────────────────────────────────────────────────────────
function Map-Point {
    param([double]$X, [double]$Y, [double]$OffX, [double]$OffY, [double]$Scale)
    return [System.Drawing.PointF]::new(
        [float]($OffX + $X * $Scale),
        [float]($OffY + $Y * $Scale))
}

# ─────────────────────────────────────────────────────────────
#  绘制蛋糕
# ─────────────────────────────────────────────────────────────
function Draw-Cake {
    param(
        [System.Drawing.Graphics]$G,
        [int]$Size,
        [bool]$WithBackground
    )

    $G.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $G.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality

    $rect = [System.Drawing.Rectangle]::new(0, 0, $Size, $Size)

    if ($WithBackground) {
        $brush = [System.Drawing.Drawing2D.LinearGradientBrush]::new(
            $rect, $primary, $primaryAlt, 45.0)
        $G.FillRectangle($brush, $rect)
        $brush.Dispose()
    }

    # 蛋糕在 SVG 里横向占 3..21（18 单位），纵向 5..20
    # 画布上占 60%，居中
    $contentW = 18.0
    $targetW = $Size * 0.60
    $scale = $targetW / $contentW

    # SVG 内容视觉中心约在 (12, 12.2)
    $offX = $Size / 2.0 - 12.0 * $scale
    $offY = $Size / 2.0 - 12.2 * $scale

    # 白色线条。线宽随缩放走，保证各密度观感一致
    $penW = [float](1.55 * $scale)
    $pen = [System.Drawing.Pen]::new(
        [System.Drawing.Color]::FromArgb(255, 255, 255, 255),
        $penW)
    $pen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
    $pen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
    $pen.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round

    # ── 1. 盘子：M3 20 h18 ────────────────────────────────
    $G.DrawLine($pen,
        (Map-Point 3 20 $offX $offY $scale),
        (Map-Point 21 20 $offX $offY $scale))

    # ── 2. 蛋糕体：M4 20 v-6 a2 2 0 0 1 2-2 h12 a2 2 0 0 1 2 2 v6 ──
    $body = [System.Drawing.Drawing2D.GraphicsPath]::new()
    $body.AddLine(
        (Map-Point 4 20 $offX $offY $scale),
        (Map-Point 4 14 $offX $offY $scale))
    # 左上圆角，半径 2
    $body.AddArc(
        [System.Drawing.RectangleF]::new(
            [float]($offX + 4 * $scale),
            [float]($offY + 12 * $scale),
            [float](4 * $scale),
            [float](4 * $scale)),
        180, 90)
    $body.AddLine(
        (Map-Point 18 12 $offX $offY $scale),
        (Map-Point 20 14 $offX $offY $scale))
    # 右上圆角
    $body.AddArc(
        [System.Drawing.RectangleF]::new(
            [float]($offX + 16 * $scale),
            [float]($offY + 12 * $scale),
            [float](4 * $scale),
            [float](4 * $scale)),
        270, 90)
    $body.AddLine(
        (Map-Point 20 14 $offX $offY $scale),
        (Map-Point 20 20 $offX $offY $scale))
    $G.DrawPath($pen, $body)
    $body.Dispose()

    # ── 3. 波浪奶油：y 在 16 与 17.5 之间起伏 ──────────────
    $wave = [System.Drawing.Drawing2D.GraphicsPath]::new()
    $wave.AddBezier(
        (Map-Point 4 16 $offX $offY $scale),
        (Map-Point 5.5 16 $offX $offY $scale),
        (Map-Point 5.5 17.5 $offX $offY $scale),
        (Map-Point 7 17.5 $offX $offY $scale))
    $wave.AddBezier(
        (Map-Point 7 17.5 $offX $offY $scale),
        (Map-Point 8.5 17.5 $offX $offY $scale),
        (Map-Point 8.5 16 $offX $offY $scale),
        (Map-Point 10 16 $offX $offY $scale))
    $wave.AddBezier(
        (Map-Point 10 16 $offX $offY $scale),
        (Map-Point 11.5 16 $offX $offY $scale),
        (Map-Point 11.5 17.5 $offX $offY $scale),
        (Map-Point 13 17.5 $offX $offY $scale))
    $wave.AddBezier(
        (Map-Point 13 17.5 $offX $offY $scale),
        (Map-Point 14.5 17.5 $offX $offY $scale),
        (Map-Point 14.5 16 $offX $offY $scale),
        (Map-Point 16 16 $offX $offY $scale))
    $wave.AddBezier(
        (Map-Point 16 16 $offX $offY $scale),
        (Map-Point 17.5 16 $offX $offY $scale),
        (Map-Point 17.5 17.5 $offX $offY $scale),
        (Map-Point 19 17.5 $offX $offY $scale))
    $G.DrawPath($pen, $wave)
    $wave.Dispose()

    # ── 4. 三根蜡烛：y 从 12 到 9 ──────────────────────────
    foreach ($cx in @(9, 12, 15)) {
        $G.DrawLine($pen,
            (Map-Point $cx 12 $offX $offY $scale),
            (Map-Point $cx 9 $offX $offY $scale))
    }

    # ── 5. 三簇火苗：小圆点 ────────────────────────────────
    $flameR = [float](0.95 * $scale)
    $flameBrush = [System.Drawing.SolidBrush]::new(
        [System.Drawing.Color]::FromArgb(255, 255, 255, 255))
    foreach ($cx in @(9, 12, 15)) {
        $p = Map-Point $cx 6.6 $offX $offY $scale
        $G.FillEllipse($flameBrush,
            [float]($p.X - $flameR),
            [float]($p.Y - $flameR),
            [float]($flameR * 2),
            [float]($flameR * 2))
    }
    $flameBrush.Dispose()

    $pen.Dispose()
}

# ─────────────────────────────────────────────────────────────
#  1. 传统图标
# ─────────────────────────────────────────────────────────────
Write-Host "生成传统图标 ..." -ForegroundColor Cyan
foreach ($d in $densities.Keys) {
    $size = $densities[$d]
    $dir = Join-Path $resDir $d
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }

    $bmp = [System.Drawing.Bitmap]::new($size, $size)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    Draw-Cake -G $g -Size $size -WithBackground $true
    $g.Dispose()

    $bmp.Save((Join-Path $dir "ic_launcher.png"),
        [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    Write-Host "  $d $size x $size" -ForegroundColor DarkGray
}

# ─────────────────────────────────────────────────────────────
#  2. 自适应图标前景层
# ─────────────────────────────────────────────────────────────
Write-Host "生成自适应图标前景层 ..." -ForegroundColor Cyan
foreach ($d in $foregroundDensities.Keys) {
    $size = $foregroundDensities[$d]
    $dir = Join-Path $resDir $d
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }

    $bmp = [System.Drawing.Bitmap]::new($size, $size)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.Clear([System.Drawing.Color]::Transparent)

    # 前景层图形只占中间 66%（安全区），避免被系统圆角裁掉
    $glyphSize = [int]($size * 0.66)
    $offset = [int](($size - $glyphSize) / 2)

    $inner = [System.Drawing.Bitmap]::new($glyphSize, $glyphSize)
    $ig = [System.Drawing.Graphics]::FromImage($inner)
    Draw-Cake -G $ig -Size $glyphSize -WithBackground $false
    $ig.Dispose()

    $g.DrawImage($inner, $offset, $offset)
    $inner.Dispose()
    $g.Dispose()

    $bmp.Save((Join-Path $dir "ic_launcher_foreground.png"),
        [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    Write-Host "  $d $size x $size" -ForegroundColor DarkGray
}

# ─────────────────────────────────────────────────────────────
#  3. 自适应图标配置
# ─────────────────────────────────────────────────────────────
Write-Host "生成自适应图标配置 ..." -ForegroundColor Cyan

$valuesDir = Join-Path $resDir "values"
if (-not (Test-Path $valuesDir)) { New-Item -ItemType Directory -Force -Path $valuesDir | Out-Null }

$bgXml = @'
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <!-- 品牌蓝。与 lib/core/constants/app_colors.dart 的 primary 一致 -->
    <color name="ic_launcher_background">#2B62D9</color>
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
Write-Host "图标生成完成（蛋糕图案）" -ForegroundColor Green
