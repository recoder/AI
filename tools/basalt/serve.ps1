#requires -Version 7.4
. "$PSScriptRoot/common.ps1"
$config = Get-BasaltConfig
$state = Get-BasaltState $config
if (-not $state.Ready) { throw 'Basalt is incomplete. Run just install basalt; just models basalt; just validate basalt.' }
$settingsPath = Join-Path $config.Application 'workspace-config.json'
Get-BasaltSettings $config | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $settingsPath -Encoding utf8
$savedPath = $env:PATH
$savedProfile = $env:USERPROFILE
New-Item -ItemType Directory -Path $config.Workspace.Paths.logs -Force | Out-Null
$log = Join-Path $config.Workspace.Paths.logs "basalt-serve-$([guid]::NewGuid().ToString('N')).log"
Start-Transcript -LiteralPath $log | Out-Null
try {
    # Upstream uses Path.home()/.cache/basalt. Keep that reconstructible state in this workspace.
    $runtimeHome = Join-Path $config.Workspace.Paths.cache 'basalt/home'
    New-Item -ItemType Directory -Path $runtimeHome -Force | Out-Null
    $env:USERPROFILE = $runtimeHome
    $dlls = @(Get-ChildItem -LiteralPath (Join-Path $config.Application '.venv/Lib/site-packages/nvidia') -Filter '*.dll' -Recurse)
    $env:PATH = ((@($dlls.DirectoryName | Select-Object -Unique) + @($savedPath)) -join ';')
    & $config.Executable serve --config $settingsPath --python $config.Python
    if ($LASTEXITCODE -ne 0) { throw "Basalt server exited $LASTEXITCODE. Inspect $log; run just validate basalt." }
} finally { $env:PATH=$savedPath; $env:USERPROFILE=$savedProfile; Stop-Transcript | Out-Null; Write-Host "Log: $log" }
