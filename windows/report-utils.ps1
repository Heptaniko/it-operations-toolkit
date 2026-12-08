function Get-ToolkitConfig {
    $path = if ($env:ITOT_CONFIG) { $env:ITOT_CONFIG } else { Join-Path $PSScriptRoot "..\config\config.json" }
    if (-not (Test-Path $path)) { $path = Join-Path $PSScriptRoot "..\config\config.example.json" }
    try { $config = Get-Content -Raw -LiteralPath $path | ConvertFrom-Json -ErrorAction Stop }
    catch { throw "Invalid toolkit configuration at '$path': $($_.Exception.Message)" }
    foreach ($metric in @('cpu', 'ram', 'disk')) {
        $warning = $config.monitoring."${metric}_warning"
        $critical = $config.monitoring."${metric}_critical"
        if ($null -eq $warning -or $null -eq $critical -or $warning -lt 0 -or $warning -ge $critical -or $critical -gt 100) {
            throw "Invalid toolkit configuration at '$path': $metric thresholds must satisfy 0 <= warning < critical <= 100."
        }
    }
    if (-not $config.network.targets -or -not $config.network.dns_test -or [int]$config.network.timeout_ms -lt 1) {
        throw "Invalid toolkit configuration at '$path': network settings are incomplete."
    }
    if (-not $config.services.windows -or -not $config.services.linux -or -not $config.reports.output_directory) {
        throw "Invalid toolkit configuration at '$path': service lists or report output directory are missing."
    }
    return $config
}

function Write-ToolkitReport {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$Module,
        [Parameter(Mandatory)][ValidateSet('OK','WARNING','CRITICAL','ERROR')][string]$Status,
        [Parameter(Mandatory)]$Results,
        [string[]]$Warnings = @(),
        [string[]]$Errors = @()
    )
    $report = [ordered]@{
        toolkit = 'IT Operations Toolkit'
        version = '2.0.0'
        hostname = [Environment]::MachineName
        platform = 'Windows'
        timestamp = [DateTime]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ssZ')
        module = $Module
        status = $Status
        results = $Results
        warnings = @($Warnings)
        errors = @($Errors)
    }
    $report | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $Path -Encoding UTF8
}
