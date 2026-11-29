
# ============================================
# IT OPERATIONS TOOLKIT
# Module: Windows System Information
# Description: Collects system diagnostics
# ============================================

# Create report directory if it does not exist
$ReportDirectory = Join-Path $PSScriptRoot "..\reports"

if (!(Test-Path $ReportDirectory)) {
    New-Item -ItemType Directory -Path $ReportDirectory -Force | Out-Null
}

# Generate timestamp
$Timestamp = Get-Date -Format "yyyy-MM-dd_HH-mm-ss"
$ReportFile = Join-Path $ReportDirectory "system-report_$Timestamp.txt"

# Collect system information
try {
    $OS = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
    $Computer = Get-CimInstance Win32_ComputerSystem -ErrorAction Stop
    $CPU = Get-CimInstance Win32_Processor -ErrorAction Stop
    $Disks = Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" -ErrorAction Stop
}
catch {
    Write-Error "Failed to collect system information: $($_.Exception.Message)"
    exit 1
}

# Calculate memory
$TotalRAM = [math]::Round($Computer.TotalPhysicalMemory / 1GB, 2)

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

# Export structured JSON report
$JsonFile = Join-Path $ReportDirectory "system-report_$Timestamp.json"

$SystemData = [PSCustomObject]@{
    Timestamp = (Get-Date -Format "yyyy-MM-dd HH:mm:ss")
    Computer = $Computer.Name
    Manufacturer = $Computer.Manufacturer
    Model = $Computer.Model
    OperatingSystem = $OS.Caption
    OSVersion = $OS.Version
    OSBuild = $OS.BuildNumber
    Processor = $CPU.Name
    Cores = $CPU.NumberOfCores
    LogicalProcessors = $CPU.NumberOfLogicalProcessors
    RAM_GB = $TotalRAM
    UptimeDays = $Uptime.Days
    UptimeHours = $Uptime.Hours
    Disks = @(
        foreach ($Disk in $Disks) {
            [PSCustomObject]@{
                Drive = $Disk.DeviceID
                TotalGB = [math]::Round($Disk.Size / 1GB, 2)
                UsedGB = [math]::Round(($Disk.Size - $Disk.FreeSpace) / 1GB, 2)
                FreeGB = [math]::Round($Disk.FreeSpace / 1GB, 2)
            }
        }
    )
}

$SystemData | ConvertTo-Json -Depth 4 |
    Out-File -FilePath $JsonFile -Encoding utf8

Write-Host ""
Write-Host "TXT report saved: $ReportFile" -ForegroundColor Green
Write-Host "JSON report saved: $JsonFile" -ForegroundColor Green
