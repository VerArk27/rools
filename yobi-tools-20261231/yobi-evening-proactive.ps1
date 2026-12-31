$ErrorActionPreference = 'SilentlyContinue'
$node = 'C:\Program Files\nodejs\node.exe'
$script = 'C:\Users\ARK-ZERO\.dsh-qqbot\workspace\yobi-evening-proactive.mjs'
& $node $script
exit $LASTEXITCODE
