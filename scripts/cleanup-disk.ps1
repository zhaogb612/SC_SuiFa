<#
.SYNOPSIS
    岁笺项目磁盘清理脚本。

.DESCRIPTION
    清理 Flutter / Dart / Gradle 构建过程中产生的可再生文件，释放磁盘空间。
    所有清理项都安全——删除后下次构建会自动重建。

    三档：
      Safe      只删纯缓存，不影响构建速度（默认）
      Standard  额外删旧版本 Gradle 缓存，下次构建稍慢
      Deep      额外删依赖缓存，下次需重新下载（最耗时）

.PARAMETER Level
    清理档位：Safe / Standard / Deep，默认 Safe。

.PARAMETER DryRun
    只报告会删什么、能省多少，不实际删除。

.PARAMETER Force
    跳过确认提示（用于定时任务）。

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\cleanup-disk.ps1

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\cleanup-disk.ps1 -Level Standard -DryRun

.NOTES
    项目根目录通过环境变量 SUIJIAN_ROOT 指定，默认取脚本上一级目录。
    工具链根目录通过 SUIJIAN_ENV_ROOT 指定，默认 D:\bbwork。
#>

[CmdletBinding()]
param(
    [ValidateSet('Safe', 'Standard', 'Deep')]
    [string]$Level = 'Safe',

    [switch]$DryRun,

    [switch]$Force
)

$ErrorActionPreference = 'Continue'

# ═══════════════════════════════════════════════════════════════
#  路径
# ═══════════════════════════════════════════════════════════════

if ($env:SUIJIAN_ROOT) {
    $ProjectRoot = $env:SUIJIAN_ROOT
} else {
    $ProjectRoot = Split-Path $PSScriptRoot -Parent
}

if ($env:SUIJIAN_ENV_ROOT) {
    $EnvRoot = $env:SUIJIAN_ENV_ROOT
} else {
    $EnvRoot = 'D:\bbwork'
}

$TotalFreed = 0

# ═══════════════════════════════════════════════════════════════
#  清理目标（Path, Level, Desc）
# ═══════════════════════════════════════════════════════════════

$GradleCaches = Join-Path $EnvRoot 'flutter-home\gradle\caches'

$Targets = @(
    @{ Path = (Join-Path $ProjectRoot 'build');             Level = 'Safe';     Desc = '项目构建产物' }
    @{ Path = (Join-Path $ProjectRoot '.dart_tool');        Level = 'Safe';     Desc = 'Dart 包缓存' }
    @{ Path = (Join-Path $ProjectRoot 'android\.gradle');   Level = 'Safe';     Desc = 'Android 本地 Gradle 状态' }
    @{ Path = (Join-Path $ProjectRoot 'android\build');     Level = 'Safe';     Desc = 'Android 构建产物' }
    @{ Path = (Join-Path $ProjectRoot 'android\app\build'); Level = 'Safe';     Desc = 'App 模块构建产物' }
    @{ Path = (Join-Path $EnvRoot 'tmp');                   Level = 'Safe';     Desc = '临时文件' }
    @{ Path = (Join-Path $EnvRoot 'flutter-home\gradle\daemon');            Level = 'Safe'; Desc = 'Gradle 守护进程日志' }
    @{ Path = (Join-Path $GradleCaches 'build-cache-1');                    Level = 'Safe'; Desc = 'Gradle 构建加速缓存' }
    @{ Path = (Join-Path $GradleCaches 'journal-1');                        Level = 'Safe'; Desc = 'Gradle 事务日志' }

    @{ Path = (Join-Path $GradleCaches 'modules-2');        Level = 'Deep';     Desc = 'Gradle 依赖缓存（需重下）' }
    @{ Path = (Join-Path $EnvRoot 'flutter-home\pub-cache');Level = 'Deep';     Desc = 'Pub 包缓存（需重下）' }
)

# 自动发现 Gradle 版本目录
$currentGradle = '9.5.0'
if (Test-Path $GradleCaches) {
    Get-ChildItem $GradleCaches -Directory -ErrorAction SilentlyContinue | ForEach-Object {
        if ($_.Name -notmatch '^\d+\.\d+(\.\d+)?$') { return }

        if ($_.Name -ne $currentGradle) {
            # 旧版本 Gradle 的整个缓存目录
            $Targets += @{
                Path  = $_.FullName
                Level = 'Standard'
                Desc  = "Gradle 旧版缓存 $($_.Name)"
            }
        } else {
            # 当前版本中的 transforms 是 AAR 解包与字节码转换的中间产物。
            # 实测可占 4 GB 以上——比模块缓存还大。
            # 删除后下次构建按需重建，不影响正确性。
            $transforms = Join-Path $_.FullName 'transforms'
            if (Test-Path $transforms) {
                $Targets += @{
                    Path  = $transforms
                    Level = 'Safe'
                    Desc  = 'Gradle 依赖转换缓存'
                }
            }
        }
    }
}

# ═══════════════════════════════════════════════════════════════
#  工具函数
# ═══════════════════════════════════════════════════════════════

function Get-PathSize {
    param([string]$Path)
    if (-not (Test-Path $Path)) { return [int64]0 }
    try {
        $item = Get-Item $Path -Force -ErrorAction Stop
        if ($item.PSIsContainer) {
            $sum = (Get-ChildItem $Path -Recurse -File -Force -ErrorAction SilentlyContinue |
                    Measure-Object -Property Length -Sum).Sum
        } else {
            $sum = $item.Length
        }
        if ($null -eq $sum) { return [int64]0 }
        return [int64]$sum
    } catch {
        return [int64]0
    }
}

function Format-Size {
    param([int64]$Bytes)
    if ($Bytes -lt 1KB) { return "$Bytes B" }
    if ($Bytes -lt 1MB) { return ('{0:N1} KB' -f ($Bytes / 1KB)) }
    if ($Bytes -lt 1GB) { return ('{0:N1} MB' -f ($Bytes / 1MB)) }
    return ('{0:N2} GB' -f ($Bytes / 1GB))
}

function Test-Included {
    param([string]$TargetLevel, [string]$CurrentLevel)
    $order = @{ 'Safe' = 0; 'Standard' = 1; 'Deep' = 2 }
    return ($order[$TargetLevel] -le $order[$CurrentLevel])
}

# ═══════════════════════════════════════════════════════════════
#  主流程
# ═══════════════════════════════════════════════════════════════

Write-Host ''
Write-Host '════════════════════════════════════════════════' -ForegroundColor Cyan
Write-Host '  岁笺 · 磁盘清理' -ForegroundColor Cyan
Write-Host '════════════════════════════════════════════════' -ForegroundColor Cyan
$modeText = if ($DryRun) { '预览（不删除）' } else { '实际执行' }
Write-Host "  档位：$Level    模式：$modeText"
Write-Host "  项目：$ProjectRoot"
Write-Host "  工具链：$EnvRoot"
Write-Host ''

if (-not (Test-Path (Join-Path $ProjectRoot 'pubspec.yaml'))) {
    Write-Host '  X 未找到 pubspec.yaml，项目路径可能有误' -ForegroundColor Red
    Write-Host '    请设置 SUIJIAN_ROOT 环境变量' -ForegroundColor Yellow
    exit 1
}

# 检查占用进程
$busy = Get-Process -Name dart, java -ErrorAction SilentlyContinue
if ($busy) {
    Write-Host '  ! 以下进程正在运行，清理可能失败：' -ForegroundColor Yellow
    $busy | Group-Object Name | ForEach-Object {
        Write-Host "      $($_.Name) x $($_.Count)" -ForegroundColor Yellow
    }
    Write-Host ''
    if (-not $Force -and -not $DryRun) {
        $ans = Read-Host '  仍要继续？(y/N)'
        if ($ans -ne 'y') {
            Write-Host '  已取消' -ForegroundColor Yellow
            exit 0
        }
    }
}

# 收集待清理项
$pending = @()
foreach ($t in $Targets) {
    if (-not (Test-Included $t.Level $Level)) { continue }
    if (-not (Test-Path $t.Path)) { continue }
    $size = Get-PathSize $t.Path
    if ($size -le 0) { continue }
    $pending += [PSCustomObject]@{
        Path  = $t.Path
        Level = $t.Level
        Desc  = $t.Desc
        Size  = $size
    }
}

if ($pending.Count -eq 0) {
    Write-Host '  没有需要清理的内容' -ForegroundColor Green
    Write-Host ''
    exit 0
}

Write-Host '  将清理：' -ForegroundColor White
Write-Host ''
$totalSize = [int64]0
foreach ($p in ($pending | Sort-Object Size -Descending)) {
    $sz = Format-Size $p.Size
    Write-Host ("    [{0,-8}] {1,10}  {2}" -f $p.Level, $sz, $p.Desc)
    Write-Host ("                {0}" -f $p.Path) -ForegroundColor DarkGray
    $totalSize += $p.Size
}
Write-Host ''
Write-Host ("  合计可释放：{0}" -f (Format-Size $totalSize)) -ForegroundColor Cyan
Write-Host ''

if ($DryRun) {
    Write-Host '  预览结束，未实际删除' -ForegroundColor Yellow
    Write-Host ''
    exit 0
}

if (-not $Force) {
    $ans = Read-Host '  确认清理？(y/N)'
    if ($ans -ne 'y') {
        Write-Host '  已取消' -ForegroundColor Yellow
        exit 0
    }
    Write-Host ''
}

# 执行
Write-Host '  开始清理...' -ForegroundColor White
$failCount = 0
foreach ($p in ($pending | Sort-Object Size -Descending)) {
    $before = Get-PathSize $p.Path
    try {
        Remove-Item $p.Path -Recurse -Force -ErrorAction Stop
        if (Test-Path $p.Path) {
            $after = Get-PathSize $p.Path
            $freed = $before - $after
            $TotalFreed += $freed
            Write-Host ("    ~ {0,10}  {1}（部分占用）" -f (Format-Size $freed), $p.Desc) -ForegroundColor Yellow
        } else {
            $TotalFreed += $before
            Write-Host ("    v {0,10}  {1}" -f (Format-Size $before), $p.Desc) -ForegroundColor Green
        }
    } catch {
        $failCount++
        Write-Host ("    x {0} -- {1}" -f $p.Desc, $_.Exception.Message) -ForegroundColor Red
    }
}

Write-Host ''
Write-Host '════════════════════════════════════════════════' -ForegroundColor Cyan
Write-Host ("  完成，释放 {0}" -f (Format-Size $TotalFreed)) -ForegroundColor Green
if ($failCount -gt 0) {
    Write-Host ("  {0} 项未能完全删除（文件被占用）" -f $failCount) -ForegroundColor Yellow
}
Write-Host ''

$hint = '下次构建速度不受影响'
if ($Level -eq 'Standard') { $hint = '下次构建会稍慢（需重建部分缓存）' }
if ($Level -eq 'Deep')     { $hint = '下次构建需重新下载依赖，耗时较长' }
Write-Host "  提示：$hint" -ForegroundColor DarkGray
Write-Host ''
