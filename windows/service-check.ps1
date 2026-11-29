
# ============================================
# IT OPERATIONS TOOLKIT
# Module: Windows Service Checker
# Description: Checks the status of Windows services
# ============================================

$ReportDirectory = Join-Path $PSScriptRoot "..\reports"

if (!(Test-Path $ReportDirectory)) {
    New-Item -ItemType Directory -Path $ReportDirectory -Force | Out-Null
}

$Timestamp = Get-Date -Format "yyyy-MM-dd_HH-mm-ss"
$ReportFile = Join-Path $ReportDirectory "service-report_$Timestamp.txt"

# Services to monitor
$Services = @(
    "wuauserv",
    "WinDefend",
    "Dhcp",
    "Dnscache",
    "EventLog"
)


$Results = foreach ($ServiceName in $Services) {

    try {
        $Service = Get-CimInstance Win32_Service `
            -Filter "Name='$ServiceName'" `
            -ErrorAction Stop
    }
    catch {
        Write-Warning "Failed to query service '$ServiceName': $($_.Exception.Message)"

        [PSCustomObject]@{
            Name      = $ServiceName
            Status    = "Query Error"
            StartMode = "Unknown"
            Result    = "ERROR"
        }

        continue
    }

    if ($Service) {

        if ($Service.StartMode -eq "Disabled") {
            $Result = "DISABLED"
        }
        elseif ($Service.State -eq "Running") {
            $Result = "OK"
        }
        elseif ($Service.State -eq "Stopped" -and $Service.StartMode -eq "Auto") {
            $Result = "WARNING"
        }
        elseif ($Service.StartMode -eq "Manual") {
            $Result = "INFO"
        }
        else {
            $Result = "WARNING"
        }
        [PSCustomObject]@{
            Name      = $Service.DisplayName
            Status    = $Service.State
            StartMode = $Service.StartMode
            Result    = $Result
        }
    }
    else {
        [PSCustomObject]@{
            Name      = $ServiceName
            Status    = "Not Found"
            StartMode = "Unknown"
            Result    = "UNKNOWN"
        }
    }
}


# Display results
Write-Host ""
Write-Host "WINDOWS SERVICE DIAGNOSTICS" -ForegroundColor Cyan
Write-Host "=========================================="

$Results | Format-Table -AutoSize

# Generate TXT report
$Report = @"
WINDOWS SERVICE DIAGNOSTICS
Date: $(Get-Date)

"@

$Report += ($Results | Format-Table -AutoSize | Out-String)

$Report | Out-File -FilePath $ReportFile -Encoding utf8

# Generate JSON report
$JsonFile = Join-Path $ReportDirectory "service-report_$Timestamp.json"

$ServiceData = [PSCustomObject]@{
    Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    Services = @($Results)
}

$ServiceData | ConvertTo-Json -Depth 4 |
    Out-File -FilePath $JsonFile -Encoding utf8

Write-Host ""
Write-Host "TXT report saved: $ReportFile" -ForegroundColor Green
Write-Host "JSON report saved: $JsonFile" -ForegroundColor Green
