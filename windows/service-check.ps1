
# ============================================
. "$PSScriptRoot\report-utils.ps1"
try { $Config = Get-ToolkitConfig } catch { Write-Error $_; exit 3 }
# IT OPERATIONS TOOLKIT
# Module: Windows Service Checker
# Description: Checks the status of Windows services
# ============================================

$ReportDirectory = Join-Path $PSScriptRoot ("..\" + [string]$Config.reports.output_directory)

if (!(Test-Path $ReportDirectory)) {
    New-Item -ItemType Directory -Path $ReportDirectory -Force | Out-Null
}

$Timestamp = Get-Date -Format "yyyy-MM-dd_HH-mm-ss-fffffff"
$ReportFile = Join-Path $ReportDirectory "service-report_$Timestamp.txt"

# Services to monitor
$Services = @($Config.services.windows)
$RequiredServices = @($Config.services.required.windows)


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
            $Result = if ($ServiceName -in $RequiredServices) { "WARNING" } else { "DISABLED" }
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

$Warnings = @($Results | Where-Object { $_.Result -in @('WARNING','UNKNOWN') } | ForEach-Object { "Service '$($_.Name)' status: $($_.Status); result: $($_.Result)." })
$Errors = @($Results | Where-Object Result -eq 'ERROR' | ForEach-Object { "Service '$($_.Name)' query failed." })
$Status = if (@($Results | Where-Object Result -eq 'ERROR').Count) { 'ERROR' } elseif (@($Results | Where-Object Result -eq 'WARNING').Count) { 'WARNING' } elseif (@($Results | Where-Object Result -eq 'UNKNOWN').Count) { 'WARNING' } else { 'OK' }
Write-ToolkitReport -Path $JsonFile -Module 'service_check' -Status $Status -Results @{ services=@($Results | ForEach-Object { [PSCustomObject]@{ name=$_.Name; state=$_.Status; start_mode=$_.StartMode; result=$_.Result } }) } -Warnings $Warnings -Errors $Errors

Write-Host ""
Write-Host "TXT report saved: $ReportFile" -ForegroundColor Green
Write-Host "JSON report saved: $JsonFile" -ForegroundColor Green
if ($Status -eq 'ERROR') { exit 2 }
if ($Status -ne 'OK') { exit 1 }
