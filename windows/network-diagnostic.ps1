
# ============================================
. "$PSScriptRoot\report-utils.ps1"
try { $Config = Get-ToolkitConfig } catch { Write-Error $_; exit 3 }
# IT OPERATIONS TOOLKIT
# Module: Windows Network Diagnostics
# Description: Checks network connectivity and configuration
# ============================================

# Report configuration
$ReportDirectory = Join-Path $PSScriptRoot ("..\" + [string]$Config.reports.output_directory)

if (!(Test-Path $ReportDirectory)) {
    New-Item -ItemType Directory -Path $ReportDirectory -Force | Out-Null
}

$Timestamp = Get-Date -Format "yyyy-MM-dd_HH-mm-ss-fffffff"
$ReportFile = Join-Path $ReportDirectory "network-report_$Timestamp.txt"
$JsonFile = Join-Path $ReportDirectory "network-report_$Timestamp.json"

# Collect network configuration
try {
    # Query the network tables separately. Get-NetIPConfiguration can fail on
    # Windows Server when it tries to assign multiple NetAdapter CIM instances
    # to its singular NetAdapter property.
    $NetworkAdapters = @(Get-NetAdapter -ErrorAction Stop |
        Where-Object { $_.Status -eq "Up" })
    $IPAddresses = @(Get-NetIPAddress -ErrorAction Stop |
        Where-Object { $_.AddressState -ne "Duplicate" })
    $DefaultRoutes = @(Get-NetRoute -DestinationPrefix "0.0.0.0/0" -ErrorAction Stop |
        Sort-Object RouteMetric)
    $DnsConfigurations = @(Get-DnsClientServerAddress -ErrorAction Stop)
}
catch {
    $message = "Failed to collect network configuration: $($_.Exception.Message)"
    try { Write-ToolkitReport -Path $JsonFile -Module 'network_diagnostic' -Status 'ERROR' -Results @{} -Errors @($message) } catch { }
    Write-Error "Failed to collect network configuration: $($_.Exception.Message)"
    exit 2
}

# Connectivity tests
$Gateway = $DefaultRoutes | Select-Object -First 1 -ExpandProperty NextHop

function Test-ToolkitPing {
    param([Parameter(Mandatory)][string]$Target, [Parameter(Mandatory)][int]$TimeoutMilliseconds)
    $ping = New-Object System.Net.NetworkInformation.Ping
    try { return $ping.Send($Target, $TimeoutMilliseconds).Status -eq [System.Net.NetworkInformation.IPStatus]::Success }
    catch { return $false }
    finally { $ping.Dispose() }
}
$GatewayTest = $false

if ($Gateway) {
    $GatewayTest = Test-ToolkitPing -Target ([string]$Gateway) -TimeoutMilliseconds ([int]$Config.network.timeout_ms)
}

$InternetResults = @(
    foreach ($InternetTarget in $Config.network.targets) {
        [PSCustomObject]@{ target=[string]$InternetTarget; reachable=[bool](Test-ToolkitPing -Target ([string]$InternetTarget) -TimeoutMilliseconds ([int]$Config.network.timeout_ms)) }
    }
)
$InternetTest = [bool](@($InternetResults | Where-Object reachable).Count)

$DNSTest = $false

try {
    Resolve-DnsName ([string]$Config.network.dns_test) -ErrorAction Stop | Out-Null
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

$ActiveIPConfigurations = foreach ($Adapter in $NetworkAdapters) {
    $AdapterAddresses = @($IPAddresses | Where-Object InterfaceIndex -eq $Adapter.InterfaceIndex)
    $AdapterDns = @($DnsConfigurations |
        Where-Object InterfaceIndex -eq $Adapter.InterfaceIndex |
        ForEach-Object { $_.ServerAddresses } | Sort-Object -Unique)
    [PSCustomObject]@{
        InterfaceAlias = $Adapter.Name
        IPv4Address = @($AdapterAddresses | Where-Object AddressFamily -eq "IPv4")
        IPv6Address = @($AdapterAddresses | Where-Object AddressFamily -eq "IPv6")
        IPv4DefaultGateway = @($DefaultRoutes | Where-Object InterfaceIndex -eq $Adapter.InterfaceIndex)
        DNSServer = [PSCustomObject]@{ ServerAddresses = $AdapterDns }
    }
}

foreach ($Configuration in $ActiveIPConfigurations) {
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
$NetworkResults = [ordered]@{
    interfaces = @(
        foreach ($Adapter in $NetworkAdapters) {
            $Configuration = $ActiveIPConfigurations | Where-Object InterfaceAlias -eq $Adapter.Name | Select-Object -First 1
            $Addresses = @($Configuration.IPv4Address.IPAddress) + @($Configuration.IPv6Address.IPAddress) | Where-Object { $_ }
            [PSCustomObject]@{ name=$Adapter.Name; status=[string]$Adapter.Status; addresses=@($Addresses) }
        }
    )
    default_gateway = $Gateway
    dns_servers = @($ActiveIPConfigurations | ForEach-Object { $_.DNSServer.ServerAddresses } | Sort-Object -Unique)
    internet_targets = $InternetResults
    connectivity_tests = [PSCustomObject]@{
        gateway_reachable = [bool]$GatewayTest
        internet_ip_reachable = [bool]$InternetTest
        dns_resolution = [bool]$DNSTest
    }
}
$Warnings = @()
if (-not $GatewayTest) { $Warnings += 'Default gateway did not respond to ICMP.' }
if (-not $InternetTest) { $Warnings += 'No configured internet target responded to ICMP.' }
if (-not $DNSTest) { $Warnings += "DNS lookup failed for $($Config.network.dns_test)." }
$Status = if ($Warnings.Count) { 'WARNING' } else { 'OK' }
Write-ToolkitReport -Path $JsonFile -Module 'network_diagnostic' -Status $Status -Results $NetworkResults -Warnings $Warnings

Write-Host ""
Write-Host "TXT report saved: $ReportFile" -ForegroundColor Green
Write-Host "JSON report saved: $JsonFile" -ForegroundColor Green
if ($Status -ne 'OK') { exit 1 }
