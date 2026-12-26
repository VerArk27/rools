#requires -Version 5.1
<#
  起 CosyVoice 服务（若还没起）并合成一句测试语音，保存到 <InstallDir>\smoke-test.wav。
  本脚本 2026-12-26 在 Yobi 本机环境验证过同等命令；首次加载模型可能 25–60 秒。
#>
param(
    [string]$InstallDir = (Join-Path $env:USERPROFILE 'yobi-voice'),
    [string]$Text = '你好，我是优比，这是本地嗓音的试听。',
    [switch]$NoStart
)
$ErrorActionPreference = 'Stop'
$InstallDir = [System.IO.Path]::GetFullPath($InstallDir)
$py = Join-Path $InstallDir 'venv-cosy\Scripts\python.exe'
$script = Join-Path $InstallDir 'cosy_service.py'
if (-not (Test-Path $py) -or -not (Test-Path $script)) { throw "没有找到安装好的 venv 或 cosy_service.py：$InstallDir" }
$base = 'http://127.0.0.1:9882'

function Test-Health {
    try { $r = Invoke-RestMethod -Uri "$base/health" -TimeoutSec 2; return [bool]$r.ok } catch { return $false }
}

if (-not (Test-Health)) {
    if ($NoStart) { throw "没有服务在监听 $base/health；去掉 -NoStart 让脚本自动拉起" }
    Write-Host '启动 cosy_service（隐藏窗口，首次加载模型约 25–60 秒）...'
    Start-Process -FilePath $py -ArgumentList @($script, '--serve') -WorkingDirectory $InstallDir -WindowStyle Hidden
    $ok = $false
    for ($i = 0; $i -lt 180; $i++) {
        Start-Sleep -Milliseconds 1000
        if (Test-Health) { $ok = $true; break }
    }
    if (-not $ok) { throw "cosy_service 180 秒内没就绪；请手动运行：`"$py`" `"$script`" --serve 查看报错" }
}

$body = @{ text = $Text; mood = 'calm'; speed = 1.0; timbre = 'xiaoyi'; volume = 0.8 } | ConvertTo-Json -Compress
$bytes = [System.Text.Encoding]::UTF8.GetBytes($body)
$out = Join-Path $InstallDir 'smoke-test.wav'
Write-Host "合成中：$Text"
$resp = Invoke-WebRequest -UseBasicParsing -Uri "$base/tts" -Method Post -ContentType 'application/json; charset=utf-8' -Body $bytes -TimeoutSec 300
[System.IO.File]::WriteAllBytes($out, $resp.Content)
Write-Host "OK：$out（$($resp.Content.Length) 字节）"
