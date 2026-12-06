param(
    [int]$Port = 8764,
    [switch]$NoBrowser
)

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $Root 'server\HttpServer.ps1')

$metricsFile = Join-Path $Root 'data\metrics.csv'

function Get-LanIpAddress {
    try {
        $route = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Sort-Object RouteMetric | Select-Object -First 1
        if ($route) {
            $addr = Get-NetIPAddress -InterfaceIndex $route.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($addr -and $addr.IPAddress) { return $addr.IPAddress }
        }
    } catch { }
    return '127.0.0.1'
}

function Get-Metrics {
    if (-not (Test-Path -LiteralPath $metricsFile)) { return @() }
    $lines = Get-Content -LiteralPath $metricsFile -Encoding UTF8 | Select-Object -Skip 1
    $items = @()
    foreach ($line in $lines) {
        $parts = $line.Split(',')
        if ($parts.Count -lt 4) { continue }
        $items += @{
            t          = $parts[0]
            cpu        = [double]$parts[1]
            ram        = [double]$parts[2]
            diskFreeGb = [double]$parts[3]
        }
    }
    return $items
}

$ip = Get-LanIpAddress
Write-Host ''
Write-Host '  PC Health' -ForegroundColor Cyan
Write-Host '  ---------' -ForegroundColor Cyan
Write-Host "  HP : http://${ip}:$Port/" -ForegroundColor Yellow
Write-Host "  PC : http://localhost:$Port/" -ForegroundColor Yellow
Write-Host ''
Write-Host '  Data dicatat oleh logger.ps1 (jalankan terpisah).' -ForegroundColor DarkGray
Write-Host ''

if (-not $NoBrowser) { Start-Process "http://localhost:$Port/" }

try {
    Start-HealthServer -Port $Port -Handler {
        param($req, $stream)
        try {
            if ($req.Path -eq '/api/info') {
                Send-JsonResponse -Stream $stream -Data @{ ip = (Get-LanIpAddress); port = $Port; hostname = $env:COMPUTERNAME }
            } elseif ($req.Path -eq '/api/metrics') {
                Send-JsonResponse -Stream $stream -Data @{ ok = $true; metrics = @(Get-Metrics) }
            } else {
                if ($req.Path -eq '/') { $req.Path = '/index.html' }
                $rel = $req.Path.TrimStart('/') -replace '/', [System.IO.Path]::DirectorySeparatorChar
                $full = Join-Path (Join-Path $Root 'public') $rel
                if ((Test-Path -LiteralPath $full -PathType Leaf) -and -not $req.Path.Contains('..')) {
                    $ext = [System.IO.Path]::GetExtension($full).ToLowerInvariant()
                    $mime = 'application/octet-stream'
                    if ($script:MimeTypes.ContainsKey($ext)) { $mime = $script:MimeTypes[$ext] }
                    Send-HttpResponse -Stream $stream -StatusCode 200 -ContentType $mime -Body ([System.IO.File]::ReadAllBytes($full))
                } else {
                    Send-HttpResponse -Stream $stream -StatusCode 404 -ContentType 'text/plain' -Body ([System.Text.Encoding]::UTF8.GetBytes('Not found'))
                }
            }
        } catch {
            try { Send-JsonResponse -Stream $stream -StatusCode 500 -Data @{ ok = $false; message = $_.Exception.Message } } catch { }
        }
    }
} finally {
    Write-Host 'Server berhenti.' -ForegroundColor DarkGray
}
