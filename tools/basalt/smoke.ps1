#requires -Version 7.4
# Explicit GPU/API test; bootstrap/doctor never start a long-lived server.
. "$PSScriptRoot/common.ps1"
$config = Get-BasaltConfig
& "$PSScriptRoot/validate.ps1"
$port = [int]$config.Declaration.settings.server.port
$address = [Net.IPAddress]::Parse($config.Declaration.settings.server.host)
if (-not [Net.IPAddress]::IsLoopback($address)) { throw 'Smoke test requires a loopback server host.' }
$listener = [Net.Sockets.TcpListener]::new($address,$port)
try { $listener.Start() } catch { throw "Port $port is occupied. Stop that server explicitly before running just test-basalt." }
finally { $listener.Stop() }
$base = "http://$($address):$port"
$prefix = Join-Path $config.Workspace.Paths.logs "basalt-smoke-$([guid]::NewGuid().ToString('N'))"
$process = Start-Process -FilePath (Get-Command pwsh).Source -ArgumentList @('-NoProfile','-File', ('"'+(Join-Path $PSScriptRoot 'serve.ps1')+'"')) -WindowStyle Hidden -PassThru -RedirectStandardOutput "$prefix.stdout.log" -RedirectStandardError "$prefix.stderr.log"
try {
    $deadline = [DateTime]::UtcNow.AddSeconds(120)
    $healthy = $false
    while ([DateTime]::UtcNow -lt $deadline) {
        if ($process.HasExited) { throw "Basalt exited before becoming healthy. Inspect $prefix.stderr.log" }
        try { $health = Invoke-RestMethod "$base/health" -TimeoutSec 2; $healthy = $health.status -eq 'ok' -and $health.service -eq 'basalt' } catch { $healthy=$false }
        if ($healthy) { break }
        Start-Sleep -Milliseconds 500
    }
    if (-not $healthy) { throw "Basalt health check timed out. Inspect $prefix.stderr.log" }
    $models = Invoke-RestMethod "$base/v1/models" -TimeoutSec 10
    $id = $models.data[0].id
    if (-not $id) { throw 'Basalt returned no model id.' }
    $request = @{model=$id; messages=@(@{role='user'; content='Reply with a short greeting.'}); max_tokens=64; reasoning_effort='none'; temperature=0} | ConvertTo-Json -Depth 6
    # A cold 13.4 GiB pack can take several minutes to read from a slower workspace drive.
    $reply = Invoke-RestMethod "$base/v1/chat/completions" -Method Post -ContentType application/json -Body $request -TimeoutSec 600
    if ([string]::IsNullOrWhiteSpace($reply.choices[0].message.content)) { throw 'Basalt returned no generated text.' }
    $reply | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath "$prefix.response.json" -Encoding utf8
    Write-Host "OK Basalt health, model discovery and GPU-backed API generation: $($reply.choices[0].message.content)"
    Write-Host "Evidence: $prefix.response.json"
} finally {
    # Terminate only the launcher and descendants created by this test.
    if (-not $process.HasExited) { $process.Kill($true); $process.WaitForExit() }
    $process.Dispose()
    Write-Host "Logs: $prefix.stdout.log / $prefix.stderr.log"
}
