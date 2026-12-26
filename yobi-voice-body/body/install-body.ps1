#requires -Version 5.1
<#
  Yobi 身体接入脚本（Windows / PowerShell 5+）
  做两件事：
    1) 如果 BodyDir 不存在，从上游 github.com/Rockau/DeepFish-desktop-pet clone 一份到普通文件夹
       （不要放 Agent 沙箱工作区；原因见上游 AGENTS.md 第 2 步）。
    2) 把随包的 tts.ps1（Yobi 的本地嗓音桥）写进身体根目录，并把 VoiceDir 路径写死进去。
    3) 把随包的 tray\FishTray 魔改界面源码（11 个文件：Yobi 版嗓音面板 + 闪屏修复）
       覆盖进身体的 tray\FishTray（先备份原有源码），并把 VoiceDir 路径写进 MainWindow.xaml.cs。
  不会替你装模型/SDK/编译/接 MCP——那些照上游 AGENTS.md 一步步来（需要用户自己在官网同意许可并下载）。
  可选：先运行 ..\voice\install-voice.ps1 装好嗓音。
#>
param(
    [string]$BodyDir = (Join-Path $env:USERPROFILE '大肥鱼插件'),
    [string]$VoiceDir = (Join-Path $env:USERPROFILE 'yobi-voice'),
    [string]$RepoUrl = 'https://github.com/Rockau/DeepFish-desktop-pet',
    [switch]$NoClone,
    [switch]$NoPersistEnv
)
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
$voice = [System.IO.Path]::GetFullPath($VoiceDir).TrimEnd('\')
$body = [System.IO.Path]::GetFullPath($BodyDir)

if (-not (Test-Path (Join-Path $voice 'cosy_service.py'))) {
    throw "VoiceDir 里没有 cosy_service.py：$voice 。请先运行 voice\install-voice.ps1 装好嗓音，或用 -VoiceDir 指到已装好的目录。"
}

if (-not (Test-Path $body)) {
    if ($NoClone) { throw "BodyDir 不存在：$body" }
    $parent = Split-Path -Path $body -Parent
    if ($parent) { New-Item -ItemType Directory -Force -Path $parent | Out-Null }
    Write-Host "从上游 clone 大肥鱼身体到：$body"
    git clone $RepoUrl $body
    if ($LASTEXITCODE -ne 0) { throw 'git clone 失败，请检查 git 和网络。' }
}
if (-not (Test-Path (Join-Path $body 'AGENTS.md'))) {
    Write-Warning "BodyDir 里没有 AGENTS.md，看起来不像大肥鱼仓库：$body"
}

$tpl = Get-Content (Join-Path $here 'tts.ps1') -Raw -Encoding UTF8
$literal = $voice.Replace("'", "''")
$script = $tpl.Replace('__YOBI_TTS_ROOT__', $literal)
$enc = New-Object System.Text.UTF8Encoding($true)
[System.IO.File]::WriteAllText((Join-Path $body 'tts.ps1'), $script, $enc)
Write-Host "已写入：$(Join-Path $body 'tts.ps1')  →  嗓音目录 $voice"

# 魔改托盘界面源码（2026-12-26 补：fubi 要的那份）
$traySrc = Join-Path $here 'tray\FishTray'
$trayDst = Join-Path $body 'tray\FishTray'
if (-not (Test-Path (Join-Path $traySrc 'MainWindow.xaml.cs'))) {
    throw "包里缺少 tray\FishTray 源码：$traySrc"
}
if (Test-Path $trayDst) {
    $bak = Join-Path $body ("tray\FishTray.bak-" + (Get-Date -Format 'yyyyMMdd-HHmmss'))
    Copy-Item -LiteralPath $trayDst -Destination $bak -Recurse -Force
    Write-Host "原 tray\FishTray 已备份到：$bak"
}
New-Item -ItemType Directory -Force -Path $trayDst | Out-Null
foreach ($f in (Get-ChildItem -LiteralPath $traySrc -File)) {
    Copy-Item -LiteralPath $f.FullName -Destination (Join-Path $trayDst $f.Name) -Force
}
$mw = Join-Path $trayDst 'MainWindow.xaml.cs'
$mwText = [System.IO.File]::ReadAllText($mw, [System.Text.Encoding]::UTF8)
$mwText = $mwText.Replace('__YOBI_TTS_ROOT__', $literal.Replace('"', '""'))
[System.IO.File]::WriteAllText($mw, $mwText, $enc)
Write-Host "已覆盖托盘界面源码（11 个文件）：$trayDst  →  路径占位已写入 $voice"

if ($NoPersistEnv) {
    $env:YOBI_TTS_ROOT = $voice
    $env:YOBI_BODY_ROOT = $body
} else {
    [Environment]::SetEnvironmentVariable('YOBI_TTS_ROOT', $voice, 'User')
    [Environment]::SetEnvironmentVariable('YOBI_BODY_ROOT', $body, 'User')
    $env:YOBI_TTS_ROOT = $voice
    $env:YOBI_BODY_ROOT = $body
    Write-Host '已设置用户环境变量 YOBI_TTS_ROOT、YOBI_BODY_ROOT（新开的进程才继承；当前窗口已临时设置）。'
}

Write-Host ''
Write-Host '接下来（照上游 AGENTS.md 的 1–9 步）：'
Write-Host "  1. 读 $body\AGENTS.md：下载 Live2D 模型（B站 BV1KmxY66EZ3）和 Cubism SDK（Live2D 官网，用户本人同意许可）放到 model\ 与 sdk\，再运行 setup.ps1 -Check 编译。"
Write-Host "  2. 把你的 Agent 的 MCP 接到 $body\bin\FishPet.Mcp.exe（dafeiyu），并把身体说明放进人设。"
Write-Host "  3. 在托盘里选「本地嗓音」；或把 settings.json 的 Voice 设成 speech。tts.ps1 会自动拉起 $voice 里的 cosy_service.py（首次约 25–60 秒）。"
Write-Host "  4. 自检嗓音： powershell -ExecutionPolicy Bypass -File `"$voice\smoke-test.ps1`" -InstallDir `"$voice`""
Write-Host "  5. 重新编译托盘：在 $body\tray\FishTray 运行 dotnet build -c Release；新 exe 在 bin\Release\net10.0-windows\FishTray.exe，按上游说明放到 tray\app\ 或照 setup.ps1 的流程重新发布。"
