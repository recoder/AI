#requires -Version 7.4
# No network/GPU required: relocation, incomplete state, and profile wiring.
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/../tools/basalt/common.ps1"
. "$PSScriptRoot/../scripts/profiles.ps1"
function Assert-Basalt([bool]$Condition,[string]$Message) { if (-not $Condition) { throw $Message } }
$savedRoot = $env:AI_WORKSPACE_ROOT
$fixture = Join-Path $script:RepositoryRoot "cache/basalt-tests/$([guid]::NewGuid().ToString('N'))"
try {
    $env:AI_WORKSPACE_ROOT = $fixture
    $config = Get-BasaltConfig
    Assert-Basalt ($config.Application.StartsWith($fixture+'\')) 'Application must follow workspace override.'
    $settings = Get-BasaltSettings $config
    $model = [IO.Path]::GetFullPath($settings.models[0].model, $config.Application)
    Assert-Basalt ($model -eq (Join-Path $config.Models 'Gemma-4-12B-it-F8.basalt')) 'Model reference must survive relocation.'
    Assert-Basalt (-not [IO.Path]::IsPathRooted($settings.models[0].model)) 'Generated model reference must be relative.'
    Assert-Basalt ($config.Declaration.settings.models[0].model -eq 'Gemma-4-12B-it-F8.basalt') 'Settings generation must not mutate manifest.'
    $state = Get-BasaltState $config
    Assert-Basalt (-not $state.Ready -and -not $state.Runtime -and -not $state.Models) 'Missing runtime/models must be incomplete.'
    Assert-Basalt (-not (Test-Path -LiteralPath $fixture)) 'State/plan/config reads must not create directories.'
    New-Item -ItemType Directory -Path $config.Models -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $config.Models 'Gemma-4-12B-it-F8.basalt') -Value 'partial'
    Assert-Basalt (-not (Get-BasaltState $config).Models) 'Truncated model must not be ready.'
    $llm = Get-WorkspaceProfile llm
    Assert-Basalt ('basalt' -in $llm.tools -and 'basalt' -in $llm.models -and 'uv' -in $llm.packages) 'LLM profile must include runtime, models and core.'
    Assert-Basalt ('vcredist-x64' -in $llm.packages) 'LLM profile must include the release binary machine runtime.'
    Assert-Basalt ('basalt' -in (Get-WorkspaceProfile full).tools) 'Full reconstruction must include Basalt.'
    Assert-Basalt ('basalt' -notin (Get-WorkspaceProfile music).tools) 'Music profile must remain scoped to music.'
    Write-Host "Basalt tests passed. Fixture retained at $fixture"
} finally { $env:AI_WORKSPACE_ROOT=$savedRoot }
