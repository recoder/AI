# Native Windows release adapter; loading it only reads configuration.
. "$PSScriptRoot/../../scripts/application-common.ps1"

function Get-BasaltConfig {
    $config = Get-ApplicationConfig basalt
    $release = $config.Declaration.release
    if ($config.Declaration.runtime -ne 'native' -or $release.sha256 -notmatch '^[a-f0-9]{64}$' -or $release.size -le 0 -or
        $release.archive -notmatch '^basalt-v[0-9.]+-windows-x64\.zip$' -or $release.directory -ne [IO.Path]::GetFileNameWithoutExtension($release.archive)) {
        throw 'Invalid Basalt Windows release declaration; inspect config/tools.yaml.'
    }
    $model = (Read-WorkspaceManifest models).models.basalt
    if ($model.path -ne $config.Declaration.model_path) { throw 'Basalt tool/model destinations disagree.' }
    foreach ($entry in $config.Declaration.settings.models) {
        if ($entry.model -notin @($model.files.name)) { throw 'Basalt settings reference an undeclared model.' }
    }
    $config | Add-Member -NotePropertyName Python -NotePropertyValue (Join-Path $config.Application '.venv/Scripts/python.exe')
    $config | Add-Member -NotePropertyName Executable -NotePropertyValue (Join-Path $config.Application 'bin/basalt.exe')
    return $config
}

function Get-BasaltSettings {
    param($Config)
    # Work on a copy: model paths remain relative to the installed config, even after relocation.
    $settings = $Config.Declaration.settings | ConvertTo-Json -Depth 20 | ConvertFrom-Json -AsHashtable
    foreach ($entry in $settings.models) {
        $entry.model = [IO.Path]::GetRelativePath($Config.Application, (Join-Path $Config.Models $entry.model)).Replace('\','/')
    }
    return $settings
}

function Get-BasaltState {
    param($Config = (Get-BasaltConfig))
    $runtime = (Test-Path -LiteralPath $Config.Python -PathType Leaf) -and (Test-Path -LiteralPath $Config.Executable -PathType Leaf)
    $models = $true
    foreach ($file in (Read-WorkspaceManifest models).models.basalt.files) {
        $path = Join-Path $Config.Models $file.name
        if (-not (Test-Path -LiteralPath $path -PathType Leaf) -or (Get-Item -LiteralPath $path).Length -ne $file.size) { $models = $false }
    }
    # Config is generated in memory at launch, so relocation never leaves stale absolute paths.
    return [pscustomobject]@{ Runtime=$runtime; Models=$models; Runner=$runtime; Ready=($runtime -and $models) }
}

function Invoke-Basalt {
    param($Config, [string[]]$Arguments, [int]$TimeoutSeconds = 60)
    $savedPath = $env:PATH
    try {
        $dlls = @(Get-ChildItem -LiteralPath (Join-Path $Config.Application '.venv/Lib/site-packages/nvidia') -Filter '*.dll' -Recurse -ErrorAction SilentlyContinue)
        $env:PATH = ((@($dlls.DirectoryName | Select-Object -Unique) + @($savedPath)) -join ';')
        $result = Invoke-WorkspaceCommand -FilePath $Config.Executable -Arguments $Arguments -TimeoutSeconds $TimeoutSeconds
        if ($result.TimedOut -or $result.ExitCode -ne 0) {
            throw "Basalt exited $($result.ExitCode), timeout=$($result.TimedOut). $($result.Output) $($result.ErrorOutput) Repair: just install basalt; check NVIDIA driver (R580+) and portable CUDA DLLs."
        }
        return $result
    } finally { $env:PATH = $savedPath }
}
