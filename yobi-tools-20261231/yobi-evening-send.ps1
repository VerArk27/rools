param([string]$DateKey = '', [switch]$Force)
$ErrorActionPreference = 'SilentlyContinue'
$node = 'C:\Program Files\nodejs\node.exe'
$script = 'C:\Users\ARK-ZERO\.dsh-qqbot\workspace\yobi-evening-send.mjs'
$nodeArgs = @($script)
if ($DateKey) { $nodeArgs += @('--date', $DateKey) }
if ($Force) { $nodeArgs += '--force' }
& $node @nodeArgs
exit $LASTEXITCODE
