
# ============================================
# IT OPERATIONS TOOLKIT
# Module: Windows Network Diagnostics
# Description: Checks network connectivity and configuration
# ============================================

# Report configuration
$ReportDirectory = Join-Path $PSScriptRoot "..\reports"

if (!(Test-Path $ReportDirectory)) {
    New-Item -ItemType Directory -Path $ReportDirectory -Force | Out-Null
}

$Timestamp = Get-Date -Format "yyyy-MM-dd_HH-mm-ss"
$ReportFile = Join-Path $ReportDirectory "network-report_$Timestamp.txt"

# Collect network configuration
try {
    $IPConfiguration = Get-NetIPConfiguration -ErrorAction Stop |
        Where-Object { $_.IPv4DefaultGateway -ne $null }

    $NetworkAdapters = Get-NetAdapter -ErrorAction Stop |
        Where-Object { $_.Status -eq "Up" }
}
catch {
    Write-Error "Failed to collect network configuration: $($_.Exception.Message)"
    exit 1
}

# Connectivity tests
$Gateway = $IPConfiguration.IPv4DefaultGateway.NextHop |
    Select-Object -First 1

$GatewayTest = $false

if ($Gateway) {
    $GatewayTest = [bool](Test-Connection -ComputerName $Gateway -Count 2 -Quiet -ErrorAction SilentlyContinue)
}

$InternetTest = [bool](Test-Connection -ComputerName "1.1.1.1" -Count 2 -Quiet -ErrorAction SilentlyContinue)

$DNSTest = $false

try {
    Resolve-DnsName "google.com" -ErrorAction Stop | Out-Null
    $DNSTest = $true
}
catch {
    $DNSTest = $false
}

# Build report
$Report = @"

==========================================
       WINDOWS NETWORK DIAGNOSTICS
==========================================

REPORT DATE: $(Get-Date)

[NETWORK ADAPTERS]
"@

foreach ($Adapter in $NetworkAdapters) {
    $Report += @"

Adapter: $($Adapter.Name)
Description: $($Adapter.InterfaceDescription)
Status: $($Adapter.Status)
"@
}

$Report += @"

[IP CONFIGURATION]
"@

foreach ($Configuration in $IPConfiguration) {
    $Report += @"

Interface: $($Configuration.InterfaceAlias)
IPv4 Address: $($Configuration.IPv4Address.IPAddress)
Gateway: $($Configuration.IPv4DefaultGateway.NextHop)
DNS Servers: $($Configuration.DNSServer.ServerAddresses -join ", ")
"@
}

$Report += @"

[CONNECTIVITY TESTS]
Gateway reachable: $GatewayTest
Internet IP reachable: $InternetTest
DNS resolution: $(if ($DNSTest) { "SUCCESS" } else { "FAILED" })

==========================================
       DIAGNOSTIC COMPLETED
==========================================
"@

# Display and export TXT report
Write-Host $Report

$Report | Out-File -FilePath $ReportFile -Encoding utf8

# Generate structured JSON report
$JsonFile = Join-Path $ReportDirectory "network-report_$Timestamp.json"

$NetworkData = [PSCustomObject]@{
    Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"

    Adapters = @(
        foreach ($Adapter in $NetworkAdapters) {
            [PSCustomObject]@{
                Name = $Adapter.Name
                Description = $Adapter.InterfaceDescription
                Status = $Adapter.Status
            }
        }
    )

    IPConfiguration = @(
        foreach ($Configuration in $IPConfiguration) {
            [PSCustomObject]@{
                Interface = $Configuration.InterfaceAlias
                IPv4Address = $Configuration.IPv4Address.IPAddress
                Gateway = $Configuration.IPv4DefaultGateway.NextHop
                DNSServers = @($Configuration.DNSServer.ServerAddresses)
            }
        }
    )

    ConnectivityTests = [PSCustomObject]@{
        GatewayReachable = [bool]$GatewayTest
        InternetIPReachable = [bool]$InternetTest
        DNSResolution = [bool]$DNSTest
    }
}

$NetworkData | ConvertTo-Json -Depth 5 |
    Out-File -FilePath $JsonFile -Encoding utf8

Write-Host ""
Write-Host "TXT report saved: $ReportFile" -ForegroundColor Green
Write-Host "JSON report saved: $JsonFile" -ForegroundColor Green
