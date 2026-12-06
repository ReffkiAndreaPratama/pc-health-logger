param(
    [int]$IntervalSec = 60,
    [int]$Samples = 0,
    [string]$OutFile = (Join-Path $PSScriptRoot 'data\metrics.csv')
)

# Mencatat CPU, RAM, dan ruang disk C: ke CSV secara berkala.
#   .\logger.ps1                       # tiap 60 dtk, terus-menerus
#   .\logger.ps1 -Samples 5 -IntervalSec 2   # 5 sampel cepat (tes)

$ErrorActionPreference = 'Stop'
$dir = Split-Path -Parent $OutFile
if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
if (-not (Test-Path -LiteralPath $OutFile)) {
    'timestamp,cpu,ramPercent,diskFreeGb' | Set-Content -LiteralPath $OutFile -Encoding UTF8
}

function Get-Sample {
    $cpu = 0
    try { $cpu = [int](Get-CimInstance Win32_PerfFormattedData_PerfOS_Processor -Filter "Name='_Total'").PercentProcessorTime } catch { }
    $ramPercent = 0
    try {
        $os = Get-CimInstance Win32_OperatingSystem
        $total = [double]$os.TotalVisibleMemorySize
        $free = [double]$os.FreePhysicalMemory
        if ($total -gt 0) { $ramPercent = [math]::Round(($total - $free) / $total * 100) }
    } catch { }
    $diskFree = 0
    try {
        $d = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'"
        if ($d) { $diskFree = [math]::Round($d.FreeSpace / 1GB, 2) }
    } catch { }
    # InvariantCulture: locale Indonesia memakai koma desimal yang merusak CSV
    $inv = [System.Globalization.CultureInfo]::InvariantCulture
    return '{0},{1},{2},{3}' -f (Get-Date).ToString('yyyy-MM-dd HH:mm:ss', $inv), $cpu, $ramPercent, ([double]$diskFree).ToString('0.##', $inv)
}

$count = 0
while ($true) {
    $line = Get-Sample
    Add-Content -LiteralPath $OutFile -Value $line -Encoding UTF8
    Write-Host $line
    $count++
    if ($Samples -gt 0 -and $count -ge $Samples) { break }
    Start-Sleep -Seconds $IntervalSec
}
Write-Host "Selesai: $count sampel -> $OutFile"
