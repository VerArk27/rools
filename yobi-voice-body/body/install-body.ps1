#requires -Version 5.1
<#
  Yobi 身体接入脚本（Windows / PowerShell 5+）
  做这几件事：
    1) 如果 BodyDir 不存在，从上游 github.com/Rockau/DeepFish-desktop-pet clone 一份到普通文件夹
       （不要放 Agent 沙箱工作区；原因见上游 AGENTS.md 第 2 步）。
    2) 把随包的 tts.ps1（Yobi 的本地嗓音桥）写进身体根目录，并把 VoiceDir 路径写死进去。
    3) 把随包的 tray\FishTray 魔改界面源码（11 个文件：Yobi 版嗓音面板 + 闪屏修复）
       覆盖进身体的 tray\FishTray（先备份原有源码），并把 VoiceDir 路径写进 MainWindow.xaml.cs。
    4) 把随包的 src\FishPet 完整源码（38 个文件，含新增 Voice.cs 与 PetWindow/Bubble/Settings/Tools
       等处的放音接入改动）覆盖进身体的 src\FishPet（先备份原有源码），并把 VoiceDir 写进 Voice.cs。
       上游新版若新增了 src\FishPet\PetWindow.Layer.cs，会被改名为 *.disabled-for-yobi-voice
       （它的三个成员在 Yobi 版 PetWindow.cs 里已有，留着会重复定义编译不过）。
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

# 魔改 FishPet 源码（2026-12-26 23:2x 补：把 tts.ps1 接进身体的那部分）
$petSrc = Join-Path $here 'src\FishPet'
$petDst = Join-Path $body 'src\FishPet'
if (-not (Test-Path (Join-Path $petSrc 'Voice.cs'))) {
    throw "包里缺少 src\FishPet 源码：$petSrc"
}
if (Test-Path $petDst) {
    $petBak = Join-Path $body ("src\FishPet.bak-" + (Get-Date -Format 'yyyyMMdd-HHmmss'))
    Copy-Item -LiteralPath $petDst -Destination $petBak -Recurse -Force
    Write-Host "原 src\FishPet 已备份到：$petBak"
}
New-Item -ItemType Directory -Force -Path $petDst | Out-Null
foreach ($f in (Get-ChildItem -LiteralPath $petSrc -File)) {
    Copy-Item -LiteralPath $f.FullName -Destination (Join-Path $petDst $f.Name) -Force
}
$layerFile = Join-Path $petDst 'PetWindow.Layer.cs'
if (Test-Path $layerFile) {
    Rename-Item -LiteralPath $layerFile -NewName 'PetWindow.Layer.cs.disabled-for-yobi-voice' -Force
    Write-Host '上游新增的 PetWindow.Layer.cs 与 Yobi 版 PetWindow.cs 重复，已改名为 .disabled-for-yobi-voice'
}
$voiceCs = Join-Path $petDst 'Voice.cs'
$voiceText = [System.IO.File]::ReadAllText($voiceCs, [System.Text.Encoding]::UTF8)
$voiceText = $voiceText.Replace('__YOBI_TTS_ROOT__', $literal.Replace('"', '""'))
[System.IO.File]::WriteAllText($voiceCs, $voiceText, $enc)
Write-Host "已覆盖 FishPet 源码（38 个文件，含 Voice.cs）：$petDst  →  路径占位已写入 $voice"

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
Write-Host "  6. 重新编译 FishPet（含 Voice.cs 放音）：在 $body\src\FishPet 运行 dotnet build -c Release，按上游 setup.ps1 的流程把新产出的 FishPet.exe/dll 等发布到 bin\，再重启桌宠；或直接重跑 setup.ps1 -Check。"
