$ErrorActionPreference = 'Stop'
$ws = 'C:\Users\ARK-ZERO\.dsh-qqbot\workspace'
$log = Join-Path $ws 'yobi-evening-proactive.log'
function Write-Log([string]$m) {
    try { Add-Content -LiteralPath $log -Value ("[{0}] {1}" -f (Get-Date -Format 'yyyy/MM/dd HH:mm:ss'), $m) -Encoding UTF8 } catch {}
}
try {
    $now = Get-Date
    if ($now.Hour -lt 19 -or $now.Hour -ge 23) {
        Write-Log 'plan: outside 19:00-23:00, skipped'
        exit 0
    }
    $day = $now.Date
    $end = $day.AddHours(20).AddMinutes(30)
    $earliest = $now.AddMinutes(2)
    if ($earliest -gt $end) {
        Write-Log 'plan: past 20:30, skipped'
        exit 0
    }
    $span = [int]($end - $earliest).TotalSeconds
    $t1 = $earliest.AddSeconds((Get-Random -Minimum 0 -Maximum ($span + 1)))
    $times = @($t1)

    $dateKey = $now.ToString('yyyy-MM-dd')
    $triggers = @()
    foreach ($t in $times) { $triggers += New-ScheduledTaskTrigger -Once -At $t }

    $sendPs1 = Join-Path $ws 'yobi-evening-send.ps1'
    $arguments = "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$sendPs1`" -DateKey $dateKey"
    $action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument $arguments
    $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Minutes 5) -MultipleInstances IgnoreNew
    $principal = New-ScheduledTaskPrincipal -UserId $env:USERNAME -LogonType Interactive -RunLevel Limited
    Register-ScheduledTask -TaskName 'YobiEveningProactiveSend' -Action $action -Trigger $triggers -Settings $settings -Principal $principal -Force | Out-Null

    $timeText = ($times | ForEach-Object { $_.ToString('HH:mm:ss') }) -join ' / '
    Write-Log "plan: registered YobiEveningProactiveSend at $timeText"
    exit 0
} catch {
    Write-Log ("plan error: " + $_.Exception.Message)
    exit 1
}
