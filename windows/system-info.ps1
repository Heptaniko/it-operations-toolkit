
# ============================================

. "$PSScriptRoot\report-utils.ps1"
try { $Config = Get-ToolkitConfig } catch { Write-Error $_; exit 3 }
# IT OPERATIONS TOOLKIT
# Module: Windows System Information
# Description: Collects system diagnostics
# ============================================

# Create report directory if it does not exist
$ReportDirectory = Join-Path $PSScriptRoot ("..\" + [string]$Config.reports.output_directory)

if (!(Test-Path $ReportDirectory)) {
    New-Item -ItemType Directory -Path $ReportDirectory -Force | Out-Null
}

# Generate timestamp
$Timestamp = Get-Date -Format "yyyy-MM-dd_HH-mm-ss-fffffff"
$ReportFile = Join-Path $ReportDirectory "system-report_$Timestamp.txt"
$JsonFile = Join-Path $ReportDirectory "system-report_$Timestamp.json"

# Collect system information
try {
    $OS = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
    $Computer = Get-CimInstance Win32_ComputerSystem -ErrorAction Stop
    $CPU = Get-CimInstance Win32_Processor -ErrorAction Stop
    $Disks = Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" -ErrorAction Stop
}
catch {
    $message = "Failed to collect system information: $($_.Exception.Message)"
    try { Write-ToolkitReport -Path $JsonFile -Module 'system_info' -Status 'ERROR' -Results @{} -Errors @($message) } catch { }
    Write-Error "Failed to collect system information: $($_.Exception.Message)"
    exit 2
}

# Calculate memory
$TotalRAM = [math]::Round($Computer.TotalPhysicalMemory / 1GB, 2)
$FreeRAM = [math]::Round($OS.FreePhysicalMemory / 1MB, 2)
$RAMUsedPercent = if ($Computer.TotalPhysicalMemory -gt 0) { [math]::Round(100 * (1 - (($OS.FreePhysicalMemory * 1KB) / $Computer.TotalPhysicalMemory)), 1) } else { $null }
$CollectionErrors = @()
try {
    $CPUUsage = [math]::Round((Get-CimInstance Win32_Processor -ErrorAction Stop | Measure-Object -Property LoadPercentage -Average).Average, 1)
    if ($null -eq $CPUUsage) { throw 'CPU load data was unavailable.' }
}
catch {
    $CPUUsage = $null
    $CollectionErrors += "CPU usage is unavailable: $($_.Exception.Message)"
}

# Calculate uptime
$Uptime = (Get-Date) - $OS.LastBootUpTime

# Build report
$Report = @"

==========================================
       WINDOWS SYSTEM INFORMATION
==========================================

REPORT DATE: $(Get-Date)

[SYSTEM]
Computer: $($Computer.Name)
Manufacturer: $($Computer.Manufacturer)
Model: $($Computer.Model)

[OPERATING SYSTEM]
OS: $($OS.Caption)
Version: $($OS.Version)
Build: $($OS.BuildNumber)

[HARDWARE]
CPU: $($CPU.Name)
Cores: $($CPU.NumberOfCores)
Logical Processors: $($CPU.NumberOfLogicalProcessors)
RAM: $TotalRAM GB

[STORAGE]
"@

foreach ($Disk in $Disks) {
    $Size = [math]::Round($Disk.Size / 1GB, 2)
    $Free = [math]::Round($Disk.FreeSpace / 1GB, 2)
    $Used = [math]::Round(($Disk.Size - $Disk.FreeSpace) / 1GB, 2)
    $Report += @"

Drive: $($Disk.DeviceID)
Total: $Size GB
Used: $Used GB
Free: $Free GB
"@
}

$Report += @"

[SYSTEM UPTIME]
Last Boot: $($OS.LastBootUpTime)
Uptime: $($Uptime.Days) days, $($Uptime.Hours) hours

==========================================
       DIAGNOSTIC COMPLETED
==========================================
"@

# Display report
Write-Host $Report


# Export TXT report
$Report | Out-File -FilePath $ReportFile -Encoding utf8

# Export standardized structured JSON report
$Warnings = @()
$Critical = $false
foreach ($metric in @(@{Name='RAM';Value=$RAMUsedPercent;Warning=$Config.monitoring.ram_warning;Critical=$Config.monitoring.ram_critical}, @{Name='CPU';Value=$CPUUsage;Warning=$Config.monitoring.cpu_warning;Critical=$Config.monitoring.cpu_critical})) {
    if ($null -ne $metric.Value -and $metric.Value -ge $metric.Critical) { $Warnings += "$($metric.Name) usage is $($metric.Value)% (critical threshold $($metric.Critical)%)."; $Critical = $true }
    elseif ($null -ne $metric.Value -and $metric.Value -ge $metric.Warning) { $Warnings += "$($metric.Name) usage is $($metric.Value)% (warning threshold $($metric.Warning)%)." }
}
$DiskResults = @(
    foreach ($Disk in $Disks) {
        $usedPercent = if ($Disk.Size -gt 0) { [math]::Round(100 * (($Disk.Size - $Disk.FreeSpace) / $Disk.Size), 1) } else { 0 }
        if ($usedPercent -ge $Config.monitoring.disk_critical) { $Critical = $true; $Warnings += "$($Disk.DeviceID) usage is $usedPercent% (critical threshold $($Config.monitoring.disk_critical)%)." }
        elseif ($usedPercent -ge $Config.monitoring.disk_warning) { $Warnings += "$($Disk.DeviceID) usage is $usedPercent% (warning threshold $($Config.monitoring.disk_warning)%)." }
        [PSCustomObject]@{ drive=$Disk.DeviceID; total_bytes=[long]$Disk.Size; used_bytes=[long]($Disk.Size - $Disk.FreeSpace); free_bytes=[long]$Disk.FreeSpace; used_percent=$usedPercent }
    }
)
$Network = @(Get-NetIPAddress -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -notlike '169.254*' -and $_.IPAddress -notin @('127.0.0.1','::1') } | Group-Object InterfaceAlias | ForEach-Object { [PSCustomObject]@{ interface=$_.Name; addresses=@($_.Group | ForEach-Object { "$($_.IPAddress)/$($_.PrefixLength)" }) } })
$Results = [ordered]@{ computer=$Computer.Name; manufacturer=$Computer.Manufacturer; model=$Computer.Model; operating_system=$OS.Caption; os_version=$OS.Version; os_build=$OS.BuildNumber; cpu_model=$CPU.Name; cpu_cores=$CPU.NumberOfCores; logical_processors=$CPU.NumberOfLogicalProcessors; cpu_usage_percent=$CPUUsage; ram_total_bytes=[long]$Computer.TotalPhysicalMemory; ram_free_bytes=[long]($OS.FreePhysicalMemory * 1KB); ram_used_percent=$RAMUsedPercent; uptime_seconds=[long]$Uptime.TotalSeconds; current_user=[Environment]::UserName; disks=$DiskResults; network_interfaces=$Network }
$status = if ($CollectionErrors.Count) { 'ERROR' } elseif ($Critical) { 'CRITICAL' } elseif ($Warnings.Count) { 'WARNING' } else { 'OK' }
Write-ToolkitReport -Path $JsonFile -Module 'system_info' -Status $status -Results $Results -Warnings $Warnings -Errors $CollectionErrors

Write-Host ""
Write-Host "TXT report saved: $ReportFile" -ForegroundColor Green
Write-Host "JSON report saved: $JsonFile" -ForegroundColor Green
if ($status -eq 'ERROR') { exit 2 }
if ($status -eq 'CRITICAL' -or $status -eq 'WARNING') { exit 1 }
