#requires -Version 7.4
[CmdletBinding()]
param([switch]$RuntimeOnly)
. "$PSScriptRoot/common.ps1"
$config = Get-BasaltConfig
$state = Get-BasaltState $config
if (-not $state.Runtime) { throw 'Basalt runtime missing. Run just install basalt.' }
$redist = Get-PackageState (Get-PackageConfig | Where-Object name -eq 'vcredist-x64')
if (-not $redist.Usable) { throw 'Microsoft Visual C++ x64 runtime 14.44+ is missing. Run bootstrap.ps1 -MachineOnly in an administrator shell, then retry just install basalt normally.' }
$primaryGpu = ([string]$config.Declaration.settings.models[0].gpu -split ',')[0]
$gpu = Invoke-WorkspaceCommand -FilePath 'nvidia-smi.exe' -Arguments @('--query-gpu=compute_cap,driver_version','--format=csv,noheader',"--id=$primaryGpu")
if ($gpu.ExitCode -ne 0 -or $gpu.Output -notmatch '(?m)^12\.0,\s*(\d+)\.' -or [int]$Matches[1] -lt 580) {
    throw 'Basalt needs an NVIDIA Blackwell sm_120 GPU and R580+ driver. Check nvidia-smi and the vendor driver installation.'
}
$imports = Invoke-WorkspaceCommand -FilePath $config.Python -Arguments @('-c','import numpy, jinja2, markupsafe, regex, yaml, tqdm, PIL, pypdf, psutil, huggingface_hub, requests, filelock; import sys; assert sys.version_info[:2] == (3,12)')
if ($imports.ExitCode -ne 0) { throw "Basalt Python imports failed: $($imports.ErrorOutput). Repair: just install basalt." }
$help = Invoke-Basalt $config @('--help')
if (($help.Output + $help.ErrorOutput) -notmatch '(?i)basalt') { throw 'Basalt executable probe returned unexpected output. Repair: just install basalt.' }
Write-Host 'OK Basalt runtime: Python imports, executable/CUDA loader, Blackwell GPU and driver.'
if (-not $RuntimeOnly) {
    & "$PSScriptRoot/../../scripts/models.ps1" -Group basalt -Check
    $file = (Read-WorkspaceManifest models).models.basalt.files[0]
    $stream = [IO.File]::OpenRead((Join-Path $config.Models $file.name))
    try { $header = [byte[]]::new(12); $null=$stream.Read($header,0,12) } finally { $stream.Dispose() }
    if ([Text.Encoding]::ASCII.GetString($header,0,8) -ne 'BASALTMF' -or [BitConverter]::ToUInt32($header,8) -ne 2) { throw 'Unsupported Basalt model header. Repair: just models basalt.' }
    Write-Host 'OK Basalt model: SHA-256 and version-2 pack header. Live inference: just basalt, then query /v1/chat/completions.'
}
