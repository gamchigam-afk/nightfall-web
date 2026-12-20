# NIGHTFALL WEB LOCAL BRIDGE
# Windows PowerShell 5.1+ | Read-only local telemetry API
$ErrorActionPreference = "Stop"
$Port = 8765
$AllowedOrigins = @(
  "https://gamchigam-afk.github.io",
  "http://127.0.0.1:5500",
  "http://localhost:5500",
  "http://127.0.0.1:8765",
  "http://localhost:8765"
)

function Get-NFBridgeSnapshot {
    $cpu = $null; $memory = $null; $gpu = $null; $temperature = $null
    try {
        $v = Get-CimInstance Win32_PerfFormattedData_PerfOS_Processor -Filter "Name='_Total'"
        if ($v) { $cpu = [math]::Round([double]$v.PercentProcessorTime, 1) }
    } catch {}
    try {
        $os = Get-CimInstance Win32_OperatingSystem
        $total = [double]$os.TotalVisibleMemorySize; $free = [double]$os.FreePhysicalMemory
        if ($total -gt 0) {
            $memory = [pscustomobject]@{
                percent = [math]::Round((($total-$free)/$total)*100,1)
                usedGB = [math]::Round(($total-$free)/1MB,2)
                totalGB = [math]::Round($total/1MB,2)
            }
        }
    } catch {}
    try {
        $rows = @(Get-CimInstance Win32_PerfFormattedData_GPUPerformanceCounters_GPUEngine |
          Where-Object { $null -ne $_.UtilizationPercentage })
        if ($rows.Count -gt 0) {
            $gpu = [math]::Round((($rows | Measure-Object UtilizationPercentage -Maximum).Maximum),1)
        }
    } catch {}
    # Reuse the NIGHTFALL core temperature function when its source is present.
    try {
        if (Get-Command NF-GetTemperature -ErrorAction SilentlyContinue) {
            $t = NF-GetTemperature
            if ($t -and $null -ne $t.C) {
                $temperature = [pscustomobject]@{ celsius=[math]::Round([double]$t.C,1); name=[string]$t.Name }
            }
        }
    } catch {}
    $disks = @()
    try {
        $disks = @(Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" | ForEach-Object {
            if ($_.Size -gt 0) {
                $used = [double]$_.Size - [double]$_.FreeSpace
                [pscustomobject]@{
                    drive=[string]$_.DeviceID
                    usedGB=[math]::Round($used/1GB,1)
                    freeGB=[math]::Round([double]$_.FreeSpace/1GB,1)
                    percent=[math]::Round(($used/[double]$_.Size)*100,1)
                }
            }
        })
    } catch {}
    $adapters = @()
    try {
        $adapters = @(Get-NetAdapter -ErrorAction Stop | Select-Object -First 12 | ForEach-Object {
            [pscustomobject]@{ name=[string]$_.Name; status=[string]$_.Status; speed=[string]$_.LinkSpeed }
        })
    } catch {}
    $processes = @()
    try {
        $processes = @(Get-Process | Sort-Object WorkingSet64 -Descending | Select-Object -First 8 | ForEach-Object {
            [pscustomobject]@{ name=[string]$_.ProcessName; pid=[int]$_.Id; memoryMB=[math]::Round($_.WorkingSet64/1MB,1) }
        })
    } catch {}
    return [pscustomobject]@{
        timestamp=(Get-Date).ToString("o")
        cpu=$(if ($null -ne $cpu) { [pscustomobject]@{percent=$cpu} } else { $null })
        memory=$memory
        gpu=$(if ($null -ne $gpu) { [pscustomobject]@{percent=$gpu} } else { $null })
        temperature=$temperature
        disks=$disks
        adapters=$adapters
        processes=$processes
    }
}

# Optional integration: load the existing NIGHTFALL core without launching its interactive menu.
$core = Join-Path $PSScriptRoot "nightfall-core.ps1"
if (Test-Path -LiteralPath $core) {
    try { . $core; Write-Host "[CORE] NIGHTFALL core loaded." -ForegroundColor Green }
    catch { Write-Host "[CORE] Core load failed; using built-in read-only collectors." -ForegroundColor Yellow }
} else {
    Write-Host "[CORE] Core adapter not installed; using built-in read-only collectors." -ForegroundColor Yellow
}

$bytes = New-Object byte[] 32
$rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
$rng.GetBytes($bytes); $rng.Dispose()
$Token = ([BitConverter]::ToString($bytes)).Replace("-","").ToLowerInvariant()
Write-Host ""
Write-Host "NIGHTFALL WEB LOCAL BRIDGE" -ForegroundColor Cyan
Write-Host "Dashboard: open index.html or the GitHub Pages site"
Write-Host "Endpoint : http://127.0.0.1:$Port"
Write-Host "Token    : $Token" -ForegroundColor Yellow
Write-Host "Keep this token private. Press Ctrl+C to stop." -ForegroundColor DarkGray
Write-Host ""

$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://127.0.0.1:$Port/")
try { $listener.Start() } catch {
    Write-Host "Could not start listener. Is port $Port already in use?" -ForegroundColor Red
    exit 1
}
try {
    while ($listener.IsListening) {
        $ctx = $listener.GetContext()
        $req = $ctx.Request; $res = $ctx.Response
        $origin = $req.Headers["Origin"]
        if ($origin -and ($AllowedOrigins -contains $origin)) {
            $res.Headers.Add("Access-Control-Allow-Origin",$origin)
            $res.Headers.Add("Vary","Origin")
            $res.Headers.Add("Access-Control-Allow-Headers","X-NIGHTFALL-TOKEN, Content-Type")
            $res.Headers.Add("Access-Control-Allow-Methods","GET, OPTIONS")
        }
        $res.Headers.Add("Cache-Control","no-store")
        try {
            if ($req.HttpMethod -eq "OPTIONS") { $res.StatusCode=204 }
            elseif ($req.HttpMethod -ne "GET") { $res.StatusCode=405 }
            elseif ($req.Url.AbsolutePath -eq "/" -or $req.Url.AbsolutePath -eq "/index.html") {
                $page = Join-Path $PSScriptRoot "index.html"
                if (Test-Path -LiteralPath $page) {
                    $res.StatusCode=200
                    $res.ContentType="text/html; charset=utf-8"
                    $out = [IO.File]::ReadAllBytes($page)
                    $res.ContentLength64=$out.Length
                    $res.OutputStream.Write($out,0,$out.Length)
                } else { $res.StatusCode=404 }
            }
            elseif ($req.Url.AbsolutePath -eq "/api/health") {
                if ($req.Headers["X-NIGHTFALL-TOKEN"] -cne $Token) { $res.StatusCode=401 }
                else {
                    $res.StatusCode=200
                    $payload = @{status="ok";version="0.1-preview";coreLoaded=[bool](Get-Command NF-GetTemperature -ErrorAction SilentlyContinue)} | ConvertTo-Json -Compress
                }
            }
            elseif ($req.Url.AbsolutePath -eq "/api/snapshot") {
                if ($req.Headers["X-NIGHTFALL-TOKEN"] -cne $Token) { $res.StatusCode=401 }
                else {
                    $res.StatusCode=200
                    $payload = Get-NFBridgeSnapshot | ConvertTo-Json -Depth 6 -Compress
                }
            }
            else { $res.StatusCode=404 }
            if ($payload) {
                $out = [Text.Encoding]::UTF8.GetBytes([string]$payload)
                $res.ContentType="application/json; charset=utf-8"
                $res.ContentLength64=$out.Length
                $res.OutputStream.Write($out,0,$out.Length)
            }
        } catch {
            $res.StatusCode=500
            $msg = [Text.Encoding]::UTF8.GetBytes('{"error":"internal_error"}')
            $res.ContentType="application/json; charset=utf-8"
            $res.ContentLength64=$msg.Length
            $res.OutputStream.Write($msg,0,$msg.Length)
        } finally { $res.Close(); $payload=$null }
    }
} finally {
    if ($listener.IsListening) { $listener.Stop() }
    $listener.Close()
}
