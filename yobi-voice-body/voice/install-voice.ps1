#requires -Version 5.1
<#
  Yobi 本地嗓音安装脚本（Windows / PowerShell 5+）
  把 voice/ 里的源码 + 参考音色拷到普通文件夹（不要放 Agent 的沙箱工作区），
  建 Python 3.12 虚拟环境，按本机实测依赖安装，下载 CosyVoice2-0.5B 权重。
  本机实测环境：Windows 10/11 x64、Python 3.12.14、torch 2.11.0+cu128、NVIDIA RTX 5060 Laptop 8GB。
  权重约 5.36GB，只在官方 ModelScope/HuggingFace 下载，不随仓库分发。
#>
param(
    [string]$InstallDir = (Join-Path $env:USERPROFILE 'yobi-voice'),
    [string]$PythonExe = 'python',
    [switch]$SkipModel,
    [switch]$SkipDeps,
    [switch]$UseUpstreamRequirements
)
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
$target = [System.IO.Path]::GetFullPath($InstallDir)

if ($target.TrimEnd('\') -eq ([System.IO.Path]::GetFullPath($here)).TrimEnd('\')) {
    throw 'InstallDir 不能就是包里的 voice 目录；请放到普通文件夹，例如 %USERPROFILE%\yobi-voice'
}

New-Item -ItemType Directory -Force -Path $target | Out-Null
Write-Host "[1/5] 复制源码和参考音色到 $target"
robocopy $here $target /E /XD venv-cosy CosyVoice2-0.5B __pycache__ /XF *.pyc /NFL /NDL /NJH /NJS /NP | Out-Null
if ($LASTEXITCODE -ge 8) { throw "复制失败（robocopy exit $LASTEXITCODE）" }

$venv = Join-Path $target 'venv-cosy'
$py = Join-Path $venv 'Scripts\python.exe'

if (-not (Test-Path $py)) {
    Write-Host '[2/5] 创建 Python 虚拟环境（需要 3.12，本机实测 3.12.14）'
    & $PythonExe -m venv $venv
    if ($LASTEXITCODE -ne 0) { throw 'python -m venv 失败：请确认 PythonExe 指向 Python 3.12，例如 python 或 py -3.12' }
}

if (-not $SkipDeps) {
    Write-Host '[3/5] 安装依赖（第一次可能要很久，约 100+ 个包）'
    & $py -m pip install --upgrade pip
    if ($UseUpstreamRequirements) { $req = Join-Path $target 'requirements-upstream.txt' } else { $req = Join-Path $target 'requirements-frozen.txt' }
    & $py -m pip install -r $req
    if ($LASTEXITCODE -ne 0) { throw 'pip install 失败：可试 -UseUpstreamRequirements，或按 README 检查 PyTorch/CUDA 版本' }
}

if (-not $SkipModel) {
    Write-Host '[4/5] 下载 CosyVoice2-0.5B 权重（约 5.36 GB）'
    & $py (Join-Path $target 'download_model.py') (Join-Path $target 'CosyVoice2-0.5B')
    if ($LASTEXITCODE -ne 0) { throw '模型下载失败：可按 README 从 ModelScope/HuggingFace 手动下载到 CosyVoice2-0.5B 目录' }
}

$cfg = Join-Path $target 'config.json'
if (-not (Test-Path $cfg)) { Copy-Item (Join-Path $target 'tts-config.example.json') $cfg }

Write-Host '[5/5] 嗓音装好了。下一步：'
Write-Host "  自检： powershell -ExecutionPolicy Bypass -File `"$target\smoke-test.ps1`" -InstallDir `"$target`""
Write-Host "  装身体： powershell -ExecutionPolicy Bypass -File `"$here\..\body\install-body.ps1`" -VoiceDir `"$target`""
