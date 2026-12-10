#requires -Version 7.4
. "$PSScriptRoot/common.ps1"
$config = Get-BasaltConfig
if (-not $IsWindows -or [Runtime.InteropServices.RuntimeInformation]::OSArchitecture -ne 'X64') { throw 'This Basalt adapter requires Windows x64 with a Blackwell GPU.' }
$release = $config.Declaration.release
$cache = Join-Path $config.Workspace.Paths.cache 'basalt'
New-Item -ItemType Directory -Path $cache, $config.Workspace.Paths.logs -Force | Out-Null
$log = Join-Path $config.Workspace.Paths.logs "basalt-install-$([guid]::NewGuid().ToString('N')).log"
Start-Transcript -LiteralPath $log | Out-Null
$savedCache = $env:UV_CACHE_DIR
try {
    $archive = Join-Path $cache $release.archive
    if (-not (Test-Path -LiteralPath $archive)) {
        $partial = "$archive.partial"
        $result = Invoke-WorkspaceCommand -FilePath 'curl.exe' -Arguments @('--fail','--location','--retry','3','--connect-timeout','20','--max-time','900','--continue-at','-','--output',$partial,$release.url) -TimeoutSeconds 1000
        if ($result.ExitCode -ne 0 -or $result.TimedOut) { throw "Release download failed ($($result.ExitCode)). Partial retained; retry just install basalt. $($result.ErrorOutput)" }
        if ((Get-Item -LiteralPath $partial).Length -ne $release.size -or (Get-FileHash -LiteralPath $partial -Algorithm SHA256).Hash -ne $release.sha256) {
            Move-Item -LiteralPath $partial -Destination "$partial.invalid-$([guid]::NewGuid().ToString('N'))"
            throw 'Release checksum mismatch; invalid bytes retained. Retry just install basalt.'
        }
        Move-Item -LiteralPath $partial -Destination $archive
    }
    if ((Get-Item -LiteralPath $archive).Length -ne $release.size -or (Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash -ne $release.sha256) {
        throw "Cached release is invalid. Preserve/resolve $archive, then retry just install basalt."
    }
    # Compare every existing managed file before copying anything. Never overwrite local edits.
    $stage = Join-Path $cache ([guid]::NewGuid().ToString('N'))
    Expand-Archive -LiteralPath $archive -DestinationPath $stage
    $source = Join-Path $stage $release.directory
    $files = @(Get-ChildItem -LiteralPath $source -File -Recurse)
    foreach ($file in $files) {
        $target = Join-Path $config.Application ([IO.Path]::GetRelativePath($source,$file.FullName))
        if ((Test-Path -LiteralPath $target) -and (Get-FileHash -LiteralPath $target).Hash -ne (Get-FileHash -LiteralPath $file.FullName).Hash) {
            throw "Managed release file differs: $target. Preserve/resolve edits before retrying just install basalt."
        }
    }
    foreach ($file in $files) {
        $target = Join-Path $config.Application ([IO.Path]::GetRelativePath($source,$file.FullName))
        if (-not (Test-Path -LiteralPath $target)) {
            New-Item -ItemType Directory -Path (Split-Path $target) -Force | Out-Null
            Copy-Item -LiteralPath $file.FullName -Destination $target
        }
    }
    $env:UV_CACHE_DIR = $config.Workspace.Paths.uv_cache
    & uv python install $config.Declaration.python
    if ($LASTEXITCODE -ne 0) { throw 'Basalt Python acquisition failed. Retry just install basalt.' }
    Initialize-ApplicationEnvironment -Config $config -Project (Join-Path $script:RepositoryRoot $config.Declaration.runtime_project)
    & "$PSScriptRoot/validate.ps1" -RuntimeOnly
    Write-Host 'Basalt runtime ready. Next: just models basalt; just validate basalt; just basalt.'
} finally {
    # Only our disposable extraction directory is removed; installed files and downloads survive.
    if ($stage -and (Test-Path -LiteralPath $stage)) {
        $resolvedStage = [IO.Path]::GetFullPath($stage)
        if ($resolvedStage.StartsWith([IO.Path]::GetFullPath($cache).TrimEnd('\')+'\', [StringComparison]::OrdinalIgnoreCase) -and
            [IO.Path]::GetFileName($resolvedStage) -match '^[a-f0-9]{32}$') { Remove-Item -LiteralPath $resolvedStage -Recurse -Force }
    }
    $env:UV_CACHE_DIR=$savedCache; Stop-Transcript | Out-Null; Write-Host "Log: $log"
}
