#requires -Version 7.4
. "$PSScriptRoot/common.ps1"
$config = Get-BasaltConfig
Write-Host "Basalt $($config.Declaration.release.version): verified Windows x64 release -> $($config.Application)"
Write-Host 'Isolated Python 3.12 with portable CUDA 13.0 runtime/cuBLAS; Blackwell GPU and R580+ driver required.'
Write-Host "Model: Gemma 4 12B F8, 13.4 GiB -> $($config.Models); 8K context, fp8 KV, localhost:18080."
Write-Host 'Next: just install basalt; just models basalt; just validate basalt; just basalt'
