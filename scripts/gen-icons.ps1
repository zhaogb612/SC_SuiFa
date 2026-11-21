#!/usr/bin/env pwsh
<#
.SYNOPSIS
    生成应用所需的 24 个 SVG 图标。

.DESCRIPTION
    图标采用统一的线性风格（stroke-width 1.5，圆角端点），
    画布 24x24，与 Phosphor / Lucide 的风格保持一致。

    为什么用脚本生成而不是直接放文件：
      · 保证 24 个图标的描边宽度、圆角、视口完全一致
      · 修改风格时只需改一处
      · 可重复生成，不依赖外部下载

    所有图标使用 currentColor，由 AppIcon 组件通过 ColorFilter 着色。

.EXAMPLE
    pwsh -File scripts/gen-icons.ps1
#>

[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"

$outDir = Join-Path $PSScriptRoot "..\assets\icons"
if (-not (Test-Path $outDir)) {
    New-Item -ItemType Directory -Force -Path $outDir | Out-Null
}

# 统一的外壳：24x24 视口，线性描边，圆角端点与连接
function New-Icon {
    param([string]$Body)
    return @"
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none"
     stroke="currentColor" stroke-width="1.5"
     stroke-linecap="round" stroke-linejoin="round">
$Body
</svg>
"@
}

$icons = @{

# ── 生日与时间 ────────────────────────────────────────────────
'cake' = @'
  <path d="M3 20h18"/>
  <path d="M4 20v-6a2 2 0 0 1 2-2h12a2 2 0 0 1 2 2v6"/>
  <path d="M4 16c1.5 0 1.5 1.5 3 1.5s1.5-1.5 3-1.5 1.5 1.5 3 1.5 1.5-1.5 3-1.5 1.5 1.5 3 1.5"/>
  <path d="M9 12V9M12 12V9M15 12V9"/>
  <circle cx="9" cy="6.5" r="0.8"/>
  <circle cx="12" cy="6.5" r="0.8"/>
  <circle cx="15" cy="6.5" r="0.8"/>
'@

'calendar' = @'
  <rect x="3.5" y="5" width="17" height="16" rx="2.5"/>
  <path d="M3.5 10h17"/>
  <path d="M8 3v4M16 3v4"/>
  <circle cx="8.5" cy="14.5" r="0.9"/>
  <circle cx="12" cy="14.5" r="0.9"/>
  <circle cx="15.5" cy="14.5" r="0.9"/>
  <circle cx="8.5" cy="18" r="0.9"/>
  <circle cx="12" cy="18" r="0.9"/>
'@

'clock' = @'
  <circle cx="12" cy="12" r="8.5"/>
  <path d="M12 7.5V12l3 2"/>
'@

# ── 通知 ─────────────────────────────────────────────────────
'bell' = @'
  <path d="M18 9a6 6 0 1 0-12 0c0 5-2 6.5-2 6.5h16S18 14 18 9z"/>
  <path d="M13.7 19a2 2 0 0 1-3.4 0"/>
'@

'bell-off' = @'
  <path d="M8.7 5.4A6 6 0 0 1 18 9c0 2 .3 3.4.7 4.4"/>
  <path d="M6.3 9.1C6.1 12.7 4 14.5 4 14.5h12.3"/>
  <path d="M13.7 19a2 2 0 0 1-3.4 0"/>
  <path d="M3 3l18 18"/>
'@

# ── 权限与安全 ────────────────────────────────────────────────
'battery' = @'
  <rect x="2.5" y="8" width="16" height="9" rx="2.5"/>
  <path d="M21 11v3"/>
  <path d="M6 11.5v3M9.5 11.5v3M13 11.5v3"/>
'@

'shield' = @'
  <path d="M12 3l7.5 3v5.5c0 4.5-3 8-7.5 9.5-4.5-1.5-7.5-5-7.5-9.5V6z"/>
  <path d="M9 12l2.2 2.2L15.5 10"/>
'@

'lock' = @'
  <rect x="4.5" y="10" width="15" height="10.5" rx="2.5"/>
  <path d="M8 10V7.5a4 4 0 0 1 8 0V10"/>
  <circle cx="12" cy="15" r="1.2"/>
'@

'unlock' = @'
  <rect x="4.5" y="10" width="15" height="10.5" rx="2.5"/>
  <path d="M8 10V7.5a4 4 0 0 1 7.5-1.9"/>
  <circle cx="12" cy="15" r="1.2"/>
'@

'fingerprint' = @'
  <path d="M5.5 10a6.5 6.5 0 0 1 13 0"/>
  <path d="M8 10.5a4 4 0 0 1 8 0c0 3-1 5.5-2 7.5"/>
  <path d="M10.5 11a1.5 1.5 0 0 1 3 0c0 3-.5 5-1.5 7"/>
  <path d="M5.5 14c0 2 .5 3.5 1.5 5"/>
'@

# ── 内容 ─────────────────────────────────────────────────────
'notebook' = @'
  <rect x="5" y="3.5" width="14" height="17" rx="2.5"/>
  <path d="M8.5 3.5v17"/>
  <path d="M11.5 8h4.5M11.5 12h4.5M11.5 16h3"/>
'@

'user' = @'
  <circle cx="12" cy="8" r="3.5"/>
  <path d="M5 20.5c0-3.5 3-6 7-6s7 2.5 7 6"/>
'@

'heart' = @'
  <path d="M12 20s-7.5-4.7-7.5-9.6A4.4 4.4 0 0 1 12 7.2a4.4 4.4 0 0 1 7.5 3.2C19.5 15.3 12 20 12 20z"/>
'@

'image' = @'
  <rect x="3.5" y="4.5" width="17" height="15" rx="2.5"/>
  <circle cx="8.5" cy="9.5" r="1.5"/>
  <path d="M3.5 16l4.5-4 3.5 3 3-2.5 5 4.5"/>
'@

# ── 操作 ─────────────────────────────────────────────────────
'search' = @'
  <circle cx="10.5" cy="10.5" r="6.5"/>
  <path d="M15.5 15.5L20 20"/>
'@

'plus' = @'
  <path d="M12 5v14M5 12h14"/>
'@

'edit' = @'
  <path d="M4 20h4l10-10-4-4L4 16z"/>
  <path d="M14.5 4.5l1.8-1.8a2 2 0 0 1 2.8 0l1.2 1.2a2 2 0 0 1 0 2.8L18.5 8.5"/>
'@

'trash' = @'
  <path d="M4 6.5h16"/>
  <path d="M9 6.5V4.5a1.5 1.5 0 0 1 1.5-1.5h3A1.5 1.5 0 0 1 15 4.5v2"/>
  <path d="M6 6.5l1 12.5a2 2 0 0 0 2 1.5h6a2 2 0 0 0 2-1.5l1-12.5"/>
  <path d="M10 10.5v6M14 10.5v6"/>
'@

'download' = @'
  <path d="M12 3.5v11"/>
  <path d="M8 11l4 4 4-4"/>
  <path d="M4.5 17v2a2 2 0 0 0 2 2h11a2 2 0 0 0 2-2v-2"/>
'@

'upload' = @'
  <path d="M12 15V4"/>
  <path d="M8 7.5l4-4 4 4"/>
  <path d="M4.5 17v2a2 2 0 0 0 2 2h11a2 2 0 0 0 2-2v-2"/>
'@

'share' = @'
  <path d="M12 3.5v11"/>
  <path d="M8 7l4-3.5L16 7"/>
  <path d="M5 13v6a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2v-6"/>
'@

# ── 导航 ─────────────────────────────────────────────────────
'chevron-right' = @'
  <path d="M9.5 5l7 7-7 7"/>
'@

'arrow-left' = @'
  <path d="M19 12H5"/>
  <path d="M11 6l-6 6 6 6"/>
'@

'settings' = @'
  <circle cx="12" cy="12" r="3"/>
  <path d="M19.4 15a1.6 1.6 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.8 2.8l-.1-.1a1.6 1.6 0 0 0-1.8-.3 1.6 1.6 0 0 0-1 1.5v.2a2 2 0 1 1-4 0v-.1a1.6 1.6 0 0 0-1-1.5 1.6 1.6 0 0 0-1.8.3l-.1.1a2 2 0 1 1-2.8-2.8l.1-.1a1.6 1.6 0 0 0 .3-1.8 1.6 1.6 0 0 0-1.5-1H3a2 2 0 1 1 0-4h.1a1.6 1.6 0 0 0 1.5-1 1.6 1.6 0 0 0-.3-1.8l-.1-.1a2 2 0 1 1 2.8-2.8l.1.1a1.6 1.6 0 0 0 1.8.3H9a1.6 1.6 0 0 0 1-1.5V3a2 2 0 1 1 4 0v.1a1.6 1.6 0 0 0 1 1.5 1.6 1.6 0 0 0 1.8-.3l.1-.1a2 2 0 1 1 2.8 2.8l-.1.1a1.6 1.6 0 0 0-.3 1.8V9a1.6 1.6 0 0 0 1.5 1h.2a2 2 0 1 1 0 4h-.1a1.6 1.6 0 0 0-1.5 1z"/>
'@
}

$written = 0
foreach ($name in $icons.Keys) {
    $svg = New-Icon -Body $icons[$name]
    $path = Join-Path $outDir "$name.svg"
    # 用 UTF-8 无 BOM 写入（SVG 不应有 BOM）
    [System.IO.File]::WriteAllText($path, $svg, [System.Text.UTF8Encoding]::new($false))
    $written++
}

Write-Host "已生成 $written 个 SVG 图标到 $outDir" -ForegroundColor Green
Write-Host ""
Get-ChildItem $outDir -Filter *.svg | Select-Object Name, @{n='字节';e={$_.Length}} | Format-Table -AutoSize
