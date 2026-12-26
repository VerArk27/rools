param(
    [Parameter(Mandatory=$true)][string]$TextPath,
    [Parameter(Mandatory=$true)][string]$WavPath,
    [int]$Rate = -1
)
# 桌宠「正常说话」的嗓子（Yobi 嗓音·移植版，2026-12-26）。按 <VoiceDir>\config.json 决定用哪套：
#   cosy  = 本地 CosyVoice2（指令控情绪，默认；吃显卡，服务常驻时约 4 秒/句）
#   local = 本地 GPT-SoVITS（v2Pro，旧方案）
#   edge  = 在线晓晓（不吃显卡）
#   sapi  = 系统自带中文语音
# 最后永远退回系统 SAPI，保证一定有声音。
$ErrorActionPreference = 'Stop'

$ttsRoot = if ($env:YOBI_TTS_ROOT) { $env:YOBI_TTS_ROOT } else { '__YOBI_TTS_ROOT__' }
$configPath = Join-Path $ttsRoot 'config.json'
$engine = 'cosy'
$voice = 'zh-CN-XiaoxiaoNeural'
$autoStart = $true
$localSpeed = 1.0
$localMood = 'auto'
$localPitch = 0.0
$localVolume = 80
$localTimbre = 'xiaoxiao'
$temperature = 1.0
$topK = 5
$topP = 1.0

$allowSapi = $false   # 机械音的 SAPI 兜底默认关掉；config 里 allow_sapi=true 才开
if (Test-Path $configPath) {
    try {
        $cfg = Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($cfg.engine) { $engine = $cfg.engine }
        if ($cfg.voice) { $voice = $cfg.voice }
        if ($null -ne $cfg.auto_start) { $autoStart = [bool]$cfg.auto_start }
        if ($null -ne $cfg.local_speed) { $localSpeed = [double]$cfg.local_speed }
        if ($cfg.local_mood) { $localMood = $cfg.local_mood }
        if ($null -ne $cfg.local_pitch) { $localPitch = [double]$cfg.local_pitch }
        if ($null -ne $cfg.local_volume) { $localVolume = [double]$cfg.local_volume }
        if ($cfg.timbre) { $localTimbre = $cfg.timbre }
        if ($null -ne $cfg.temperature) { $temperature = [double]$cfg.temperature }
        if ($null -ne $cfg.top_k) { $topK = [int]$cfg.top_k }
        if ($null -ne $cfg.top_p) { $topP = [double]$cfg.top_p }
        if ($null -ne $cfg.allow_sapi) { $allowSapi = [bool]$cfg.allow_sapi }
    } catch { }
}

$text = [System.IO.File]::ReadAllText($TextPath, [System.Text.Encoding]::UTF8).Trim()
$dbg = Join-Path $ttsRoot 'tts-debug.log'
function Log-Debug([string]$m) { try { Add-Content -LiteralPath $dbg -Value ("{0}  {1}" -f (Get-Date -Format 'HH:mm:ss'), $m) -Encoding UTF8 } catch { } }
Log-Debug ("start engine={0} text={1} out={2}" -f $engine, $text.Substring(0, [Math]::Min(20, $text.Length)), $WavPath)
if (-not $text) { Log-Debug 'empty text, return'; return }

function Get-Mood([string]$t) {
    if ($t -match '！|!') { return 'happy' }
    if ($t -match '……|…|难受|难过|累|对不起|不敢|怕') { return 'sad' }
    return 'calm'
}

# 每种后端的：端口、脚本、工作目录、venv python
$backends = @{
    cosy = @{ Port = 9882; Script = (Join-Path $ttsRoot 'cosy_service.py'); Work = (Join-Path $ttsRoot 'CosyVoice-main'); Py = (Join-Path $ttsRoot 'venv-cosy\Scripts\python.exe') }
}

function Test-Backend($b) {
    try { $null = Invoke-RestMethod -Uri "http://127.0.0.1:$($b.Port)/health" -TimeoutSec 2; return $true } catch { return $false }
}

function Start-Backend($b) {
    if (-not (Test-Path $b.Py) -or -not (Test-Path $b.Script)) { return $false }
    # 端口没通、但进程还挂着：多半是上一次加载卡住了，先清掉再起，免得两个抢同一个模型
    try {
        Get-CimInstance Win32_Process -ErrorAction Stop |
            Where-Object { $_.Name -eq 'python.exe' -and $_.ExecutablePath -like ((Split-Path $b.Py) + '*') -and $_.CommandLine -like '*cosy_service.py*' } |
            ForEach-Object { try { Stop-Process -Id $_.ProcessId -Force } catch { } }
        Start-Sleep -Seconds 1
    } catch { }
    Start-Process -FilePath $b.Py -ArgumentList $b.Script, '--serve' -WorkingDirectory $b.Work -WindowStyle Hidden
    for ($i = 0; $i -lt 180; $i++) {
        Start-Sleep -Milliseconds 800
        if (Test-Backend $b) { return $true }
    }
    return $false
}

function Try-Local([string]$t, [string]$outPath) {
    $b = $backends[$engine]
    if (-not $b) { return $false }
    if (-not (Test-Backend $b)) {
        if (-not $autoStart) { return $false }
        if (-not (Start-Backend $b)) { return $false }
    }
    try {
        $mood = if ($localMood -ne 'auto') { $localMood } else { Get-Mood $t }
        $body = @{ text = $t; mood = $mood; speed = $localSpeed; pitch = $localPitch
                   timbre = $localTimbre; volume = ($localVolume / 100.0)
                   temperature = $temperature; top_k = $topK; top_p = $topP } | ConvertTo-Json -Compress
        $bytes = [System.Text.Encoding]::UTF8.GetBytes($body)
        $resp = Invoke-WebRequest -Uri "http://127.0.0.1:$($b.Port)/tts" -Method Post -ContentType 'application/json; charset=utf-8' -Body $bytes -TimeoutSec 300 -UseBasicParsing
        if ($resp.RawContentLength -lt 2000) { return $false }
        [System.IO.File]::WriteAllBytes($outPath, $resp.Content)
        return $true
    } catch { return $false }
}

function Try-Edge([string]$t, [string]$outPath) {
    $py = Join-Path $ttsRoot 'venv-cosy\Scripts\python.exe'
    if (-not (Test-Path $py)) { return $false }
    $tmp = [System.IO.Path]::GetTempFileName() + '.mp3'
    try {
        $ratePct = [int](($Rate + 1) * 8)
        $rateStr = if ($ratePct -ge 0) { "+$ratePct%" } else { "$ratePct%" }
        $psi = New-Object System.Diagnostics.ProcessStartInfo($py)
        foreach ($a in @('-m', 'edge_tts', '--voice', $voice, '--rate', $rateStr, '--text', $t, '--write-media', $tmp)) { $psi.ArgumentList.Add($a) }
        $psi.UseShellExecute = $false
        $psi.CreateNoWindow = $true
        $psi.RedirectStandardError = $true
        $proc = [System.Diagnostics.Process]::Start($psi)
        $null = $proc.StandardError.ReadToEnd()
        if (-not $proc.WaitForExit(30000)) { try { $proc.Kill() } catch {}; return $false }
        if ($proc.ExitCode -ne 0 -or -not (Test-Path $tmp)) { return $false }
        if ((Get-Item $tmp).Length -lt 2000) { return $false }
        Copy-Item -LiteralPath $tmp -Destination $outPath -Force
        return $true
    } catch { return $false } finally { if (Test-Path $tmp) { Remove-Item $tmp -Force -ErrorAction SilentlyContinue } }
}

function Write-Sapi([string]$t, [string]$outPath) {
    Add-Type -AssemblyName System.Speech
    $synth = New-Object System.Speech.Synthesis.SpeechSynthesizer
    foreach ($installed in $synth.GetInstalledVoices()) {
        if ($installed.VoiceInfo.Culture.Name -like 'zh*') { $synth.SelectVoice($installed.VoiceInfo.Name); break }
    }
    $synth.Rate = $Rate
    $synth.SetOutputToWaveFile($outPath)
    $synth.Speak($t)
    $synth.Dispose()
}

try {
switch ($engine) {
    'cosy'  { if (Try-Local $text $WavPath) { return } }
    'local' { if (Try-Local $text $WavPath) { return } }
    'edge'  { Log-Debug "local failed, try edge"
if (Try-Edge $text $WavPath) { Log-Debug "edge ok"; return } }
}
Log-Debug "local failed, try edge"
if (Try-Edge $text $WavPath) { Log-Debug "edge ok"; return }
if ($allowSapi) {
    Log-Debug "sapi fallback"
    Write-Sapi $text $WavPath
} else {
    Log-Debug "all engines failed; stay silent"
    exit 1
}
} catch {
    Log-Debug ("ERROR: " + $_.Exception.GetType().Name + " " + $_.Exception.Message)
    throw
}
