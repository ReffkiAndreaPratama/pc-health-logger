# PC Health Logger self-test
# Usage: powershell -ExecutionPolicy Bypass -File .\Test-HealthLogger.ps1

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$script:Pass = 0
$script:Fail = 0
$script:ServerFiles = @()

function Test-Item {
    param([string]$Name, [scriptblock]$Body)
    try {
        & $Body
        Write-Host "  PASS  $Name" -ForegroundColor Green
        $script:Pass++
    } catch {
        Write-Host "  FAIL  $Name" -ForegroundColor Red
        Write-Host "        $($_.Exception.Message)" -ForegroundColor DarkRed
        $script:Fail++
    }
}

function Get-FreePort {
    $listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, 0)
    $listener.Start()
    try { return ([System.Net.IPEndPoint]$listener.LocalEndpoint).Port } finally { $listener.Stop() }
}

function Start-TestServer {
    param([int]$Port)
    $launcher = Join-Path $Root 'Start-Health.ps1'
    $argLine = '-NoProfile -ExecutionPolicy Bypass -File "{0}" -Port {1} -NoBrowser' -f $launcher, $Port
    $outFile = Join-Path $env:TEMP ('pchealth_selftest_' + [guid]::NewGuid().ToString('N') + '.out')
    $errFile = $outFile -replace '\.out$', '.err'
    $script:ServerFiles += $outFile, $errFile
    $proc = Start-Process powershell -ArgumentList $argLine -PassThru -WindowStyle Hidden -RedirectStandardOutput $outFile -RedirectStandardError $errFile
    return @{ Proc = $proc; Out = $outFile; Err = $errFile }
}

function Wait-TestServer {
    param([int]$Port, $Server)
    for ($i = 0; $i -lt 40; $i++) {
        Start-Sleep -Milliseconds 500
        if ($Server.Proc.HasExited) { throw "Test server exited too early (exit code $($Server.Proc.ExitCode))" }
        $client = [System.Net.Sockets.TcpClient]::new()
        try {
            $async = $client.ConnectAsync('127.0.0.1', $Port)
            if ($async.Wait(1000) -and $client.Connected) { return }
        } catch { } finally { $client.Dispose() }
    }
    $diag = ''
    if (Test-Path $Server.Out) { $diag += "`n" + (Get-Content $Server.Out -Raw) }
    if (Test-Path $Server.Err) { $diag += "`n" + (Get-Content $Server.Err -Raw) }
    throw "Server not ready on port $Port$diag"
}

function Stop-TestServer {
    param($Server)
    if ($Server -and $Server.Proc -and -not $Server.Proc.HasExited) {
        Stop-Process -Id $Server.Proc.Id -Force -ErrorAction SilentlyContinue
        Start-Sleep -Milliseconds 300
    }
}

Write-Host ''
Write-Host '  PC Health Logger - Self Test' -ForegroundColor Cyan
Write-Host '  ----------------------------' -ForegroundColor Cyan
Write-Host ''

$tmp = Join-Path $env:TEMP ('pchealth_test_' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tmp -Force | Out-Null

$metricsFile = Join-Path $Root 'data\metrics.csv'
$hadData = Test-Path -LiteralPath $metricsFile
$backup = $null
if ($hadData) { $backup = Get-Content -LiteralPath $metricsFile -Raw -Encoding UTF8 }

$server = $null
try {
    Test-Item 'logger writes valid CSV samples' {
        $csv = Join-Path $tmp 'logger-test.csv'
        & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Root 'logger.ps1') -Samples 3 -IntervalSec 1 -OutFile $csv | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "logger exited with $LASTEXITCODE" }
        $lines = @(Get-Content -LiteralPath $csv | Where-Object { $_.Trim() })
        if ($lines.Count -ne 4) { throw "expected header + 3 samples, got $($lines.Count) lines" }
        if ($lines[0].Trim() -ne 'timestamp,cpu,ramPercent,diskFreeGb') { throw "bad header: $($lines[0])" }
        foreach ($line in $lines[1..3]) {
            $parts = $line.Split(',')
            if ($parts.Count -ne 4) { throw "bad row: $line" }
            if ($parts[0] -notmatch '^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}$') { throw "bad timestamp: $($parts[0])" }
            foreach ($p in $parts[1..3]) {
                if ($p -notmatch '^\d+([.]\d+)?$') { throw "non-numeric or non-invariant value: $p" }
            }
        }
    }

    # Known data for the API tests (the real file is restored afterwards).
    New-Item -ItemType Directory -Path (Join-Path $Root 'data') -Force | Out-Null
    $testCsv = "timestamp,cpu,ramPercent,diskFreeGb`r`n2026-01-01 10:00:00,11,22,33.5`r`n2026-01-01 10:01:00,44,55,66.25`r`n"
    [System.IO.File]::WriteAllText($metricsFile, $testCsv, (New-Object System.Text.UTF8Encoding($false)))

    $Port = Get-FreePort
    $Base = "http://127.0.0.1:$Port"
    $server = Start-TestServer -Port $Port
    Wait-TestServer -Port $Port -Server $server

    Test-Item 'info endpoint responds' {
        $info = Invoke-RestMethod "$Base/api/info"
        if (-not $info.port) { throw 'missing port field' }
        if ([int]$info.port -ne $Port) { throw "unexpected port $($info.port)" }
        if (-not $info.hostname) { throw 'missing hostname field' }
    }

    Test-Item 'UI and static assets are served' {
        $html = (Invoke-WebRequest "$Base/" -UseBasicParsing).Content
        if ($html -notmatch 'PC Health') { throw 'index.html invalid' }
        $css = (Invoke-WebRequest "$Base/css/style.css" -UseBasicParsing).Content
        if ($css -notmatch '\.stat-card') { throw 'style.css invalid' }
        $js = (Invoke-WebRequest "$Base/js/app.js" -UseBasicParsing).Content
        if ($js -notmatch 'api/metrics') { throw 'app.js invalid' }
    }

    Test-Item 'metrics endpoint parses the CSV' {
        $r = Invoke-RestMethod "$Base/api/metrics"
        if (-not $r.ok) { throw 'ok is false' }
        $m = @($r.metrics)
        if ($m.Count -ne 2) { throw "expected 2 metrics, got $($m.Count)" }
        $last = $m[-1]
        if ([double]$last.cpu -ne 44) { throw "cpu mismatch: $($last.cpu)" }
        if ([double]$last.ram -ne 55) { throw "ram mismatch: $($last.ram)" }
        if ([double]$last.diskFreeGb -ne 66.25) { throw "disk mismatch: $($last.diskFreeGb)" }
        if ($last.t -ne '2026-01-01 10:01:00') { throw "timestamp mismatch: $($last.t)" }
    }

    Test-Item 'metrics endpoint handles an empty history' {
        [System.IO.File]::WriteAllText($metricsFile, "timestamp,cpu,ramPercent,diskFreeGb`r`n", (New-Object System.Text.UTF8Encoding($false)))
        $r = Invoke-RestMethod "$Base/api/metrics"
        if (-not $r.ok) { throw 'ok is false' }
        if (@($r.metrics).Count -ne 0) { throw 'expected an empty metrics list' }
    }

    Test-Item '404 for a missing file' {
        try {
            Invoke-WebRequest "$Base/tidak-ada.xyz" -UseBasicParsing | Out-Null
            throw 'missing file should return 404'
        } catch {
            $resp = $_.Exception.Response
            if ($resp -and [int]$resp.StatusCode -eq 404) { return }
            throw
        }
    }
} finally {
    Stop-TestServer $server
    if ($hadData) {
        [System.IO.File]::WriteAllText($metricsFile, $backup, (New-Object System.Text.UTF8Encoding($false)))
    } elseif (Test-Path -LiteralPath $metricsFile) {
        Remove-Item -LiteralPath $metricsFile -Force -ErrorAction SilentlyContinue
    }
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
    foreach ($f in $script:ServerFiles) { Remove-Item $f -Force -ErrorAction SilentlyContinue }
    Write-Host ''
    Write-Host "  Result: $script:Pass passed, $script:Fail failed" -ForegroundColor $(if ($script:Fail -eq 0) { 'Green' } else { 'Red' })
    Write-Host ''
}

if ($script:Fail -gt 0) { exit 1 }
