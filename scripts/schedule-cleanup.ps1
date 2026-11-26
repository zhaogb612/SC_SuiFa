<#
.SYNOPSIS
    注册或移除岁笺项目的定时磁盘清理任务。

.DESCRIPTION
    用 Windows 任务计划程序，在指定时间自动运行 cleanup-disk.ps1。

    三种预设：
      Daily    每天一次（默认凌晨 3 点）
      Weekly   每周一次（默认周日凌晨 3 点）
      Startup  每次登录时

.PARAMETER Action
    Register 注册任务 / Unregister 移除任务 / Status 查看状态

.PARAMETER Preset
    Daily / Weekly / Startup

.PARAMETER Level
    清理档位，传给 cleanup-disk.ps1。默认 Safe。

.PARAMETER Time
    执行时间（HH:mm），仅 Daily / Weekly 有效。默认 03:00。

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\schedule-cleanup.ps1 -Action Register

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\schedule-cleanup.ps1 -Action Register -Preset Weekly -Level Standard -Time 22:00

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\schedule-cleanup.ps1 -Action Unregister
#>

[CmdletBinding()]
param(
    [ValidateSet('Register', 'Unregister', 'Status')]
    [string]$Action = 'Status',

    [ValidateSet('Daily', 'Weekly', 'Startup')]
    [string]$Preset = 'Daily',

    [ValidateSet('Safe', 'Standard', 'Deep')]
    [string]$Level = 'Safe',

    [string]$Time = '03:00'
)

$ErrorActionPreference = 'Stop'
$TaskName = 'SuiJian-DiskCleanup'

# ═══════════════════════════════════════════════════════════════
#  路径
# ═══════════════════════════════════════════════════════════════

$CleanupScript = Join-Path $PSScriptRoot 'cleanup-disk.ps1'

$ProjectRoot = if ($env:SUIJIAN_ROOT) {
    $env:SUIJIAN_ROOT
} else {
    Split-Path $PSScriptRoot -Parent
}

$EnvRoot = if ($env:SUIJIAN_ENV_ROOT) {
    $env:SUIJIAN_ENV_ROOT
} else {
    'D:\bbwork'
}

Write-Host ''
Write-Host '════════════════════════════════════════════════' -ForegroundColor Cyan
Write-Host '  岁笺 · 定时清理' -ForegroundColor Cyan
Write-Host '════════════════════════════════════════════════' -ForegroundColor Cyan
Write-Host "  任务名：$TaskName"
Write-Host "  清理脚本：$CleanupScript"
Write-Host ''

# ═══════════════════════════════════════════════════════════════
#  查看状态
# ═══════════════════════════════════════════════════════════════

if ($Action -eq 'Status') {
    $task = Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue
    if (-not $task) {
        Write-Host '  当前未注册定时任务' -ForegroundColor Yellow
        Write-Host ''
        Write-Host '  注册命令：' -ForegroundColor White
        Write-Host "    powershell -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Action Register" -ForegroundColor DarkGray
        Write-Host ''
        exit 0
    }

    $info = Get-ScheduledTaskInfo -TaskName $TaskName -ErrorAction SilentlyContinue
    Write-Host '  已注册' -ForegroundColor Green
    Write-Host "    状态：$($task.State)"
    Write-Host "    上次运行：$($info.LastRunTime)"
    Write-Host "    上次结果：$($info.LastTaskResult)"
    Write-Host "    下次运行：$($info.NextRunTime)"
    Write-Host ''
    Write-Host '  触发器：' -ForegroundColor White
    $task.Triggers | ForEach-Object {
        Write-Host "    $($_.CimClass.CimClassName)"
    }
    Write-Host ''
    Write-Host '  操作：' -ForegroundColor White
    $task.Actions | ForEach-Object {
        Write-Host "    $($_.Execute) $($_.Arguments)"
    }
    Write-Host ''
    exit 0
}

# ═══════════════════════════════════════════════════════════════
#  移除任务
# ═══════════════════════════════════════════════════════════════

if ($Action -eq 'Unregister') {
    $task = Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue
    if (-not $task) {
        Write-Host '  任务不存在，无需移除' -ForegroundColor Yellow
        Write-Host ''
        exit 0
    }

    try {
        Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false -ErrorAction Stop
        Write-Host '  已移除定时任务' -ForegroundColor Green
    } catch {
        Write-Host "  移除失败：$($_.Exception.Message)" -ForegroundColor Red
        Write-Host '  可能需要以管理员身份运行' -ForegroundColor Yellow
        exit 1
    }
    Write-Host ''
    exit 0
}

# ═══════════════════════════════════════════════════════════════
#  注册任务
# ═══════════════════════════════════════════════════════════════

if (-not (Test-Path $CleanupScript)) {
    Write-Host "  X 找不到清理脚本：$CleanupScript" -ForegroundColor Red
    exit 1
}

# 先移除同名旧任务，避免冲突
$old = Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue
if ($old) {
    Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false -ErrorAction SilentlyContinue
    Write-Host '  已移除旧的同名任务' -ForegroundColor DarkGray
}

# 构造动作：用 Bypass 绕过执行策略，-Force 跳过确认
# 环境变量在这里显式传入，因为计划任务的运行环境不继承当前会话的变量
$argLine = '-NoProfile -ExecutionPolicy Bypass -File "{0}" -Level {1} -Force' -f $CleanupScript, $Level

$taskAction = New-ScheduledTaskAction `
    -Execute 'powershell.exe' `
    -Argument $argLine `
    -WorkingDirectory $PSScriptRoot

# 构造触发器
$taskTrigger = switch ($Preset) {
    'Daily'   { New-ScheduledTaskTrigger -Daily -At $Time }
    'Weekly'  { New-ScheduledTaskTrigger -Weekly -DaysOfWeek Sunday -At $Time }
    'Startup' { New-ScheduledTaskTrigger -AtLogOn }
}

# 设置：允许在电池上运行（笔记本常见），不因空闲而跳过
$settings = New-ScheduledTaskSettingsSet `
    -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries `
    -StartWhenAvailable `
    -ExecutionTimeLimit (New-TimeSpan -Minutes 30)

# 用当前用户身份运行，不需要管理员
$principal = New-ScheduledTaskPrincipal `
    -UserId $env:USERNAME `
    -LogonType Interactive `
    -RunLevel Limited

try {
    Register-ScheduledTask `
        -TaskName $TaskName `
        -Action $taskAction `
        -Trigger $taskTrigger `
        -Settings $settings `
        -Principal $principal `
        -Description '岁笺项目磁盘清理：删除构建产物与缓存，释放空间' `
        -Force | Out-Null

    Write-Host '  已注册定时任务' -ForegroundColor Green
    Write-Host ''
    Write-Host "    频率：$Preset"
    if ($Preset -ne 'Startup') {
        Write-Host "    时间：$Time"
    }
    Write-Host "    档位：$Level"
    Write-Host ''
    Write-Host '  说明：' -ForegroundColor White
    Write-Host '    · 任务以当前用户身份运行，不需要管理员权限' -ForegroundColor DarkGray
    Write-Host '    · 清理时如果检测到构建进程在运行，仍会继续执行' -ForegroundColor DarkGray
    Write-Host '    · 查看状态：-Action Status' -ForegroundColor DarkGray
    Write-Host '    · 移除任务：-Action Unregister' -ForegroundColor DarkGray
    Write-Host ''

    # 立即跑一次预览，让用户确认脚本本身可用
    Write-Host '  当前磁盘可清理量（预览）：' -ForegroundColor White
    & powershell -NoProfile -ExecutionPolicy Bypass -File $CleanupScript -Level $Level -DryRun 2>&1 |
        Where-Object { $_ -match '合计可释放|没有需要清理' } |
        ForEach-Object { Write-Host "    $_" -ForegroundColor DarkGray }
    Write-Host ''
} catch {
    Write-Host "  注册失败：$($_.Exception.Message)" -ForegroundColor Red
    Write-Host '  可能的原因：' -ForegroundColor Yellow
    Write-Host '    · 任务计划程序服务未运行' -ForegroundColor DarkGray
    Write-Host '    · 组策略禁止创建任务' -ForegroundColor DarkGray
    exit 1
}
