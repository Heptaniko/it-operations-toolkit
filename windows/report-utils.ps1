function Write-ToolkitLog {
    param(
        [Parameter(Mandatory)][string]$Module,
        [Parameter(Mandatory)][ValidateSet('INFO','WARNING','ERROR')][string]$Level,
        [Parameter(Mandatory)][string]$Message,
        [string]$Exception
    )
    $directory = if ($env:ITOT_LOGS) { $env:ITOT_LOGS } else { Join-Path $PSScriptRoot "..\logs" }
    if (-not (Test-Path $directory)) { New-Item -ItemType Directory -Path $directory -Force | Out-Null }
    $event = [ordered]@{
        timestamp = [DateTime]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ssZ')
        module = $Module
        level = $Level
        message = $Message
        exception = $Exception
    }
    $line = $event | ConvertTo-Json -Compress
    Add-Content -LiteralPath (Join-Path $directory 'toolkit.log') -Value $line -Encoding UTF8
}

function Get-ToolkitConfig {
    $path = if ($env:ITOT_CONFIG) { $env:ITOT_CONFIG } else { Join-Path $PSScriptRoot "..\config\config.json" }
    if (-not (Test-Path $path)) { $path = Join-Path $PSScriptRoot "..\config\config.example.json" }
    try { $config = Get-Content -Raw -LiteralPath $path | ConvertFrom-Json -ErrorAction Stop }
    catch {
        $message = "Invalid toolkit configuration at '$path': $($_.Exception.Message)"
        Write-ToolkitLog -Module 'configuration' -Level 'ERROR' -Message 'Invalid configuration' -Exception $message
        throw $message
    }
    foreach ($metric in @('cpu', 'ram', 'disk')) {
        $warning = $config.monitoring."${metric}_warning"
        $critical = $config.monitoring."${metric}_critical"
        if ($null -eq $warning -or $null -eq $critical -or $warning -lt 0 -or $warning -ge $critical -or $critical -gt 100) {
            $message = "Invalid toolkit configuration at '$path': $metric thresholds must satisfy 0 <= warning < critical <= 100."
            Write-ToolkitLog -Module 'configuration' -Level 'ERROR' -Message 'Invalid threshold configuration' -Exception $message
            throw $message
        }
    }
    if (-not $config.network.targets -or -not $config.network.dns_test -or [int]$config.network.timeout_ms -lt 1) {
        throw "Invalid toolkit configuration at '$path': network settings are incomplete."
    }
    if (-not $config.services.windows -or -not $config.services.linux -or $null -eq $config.services.required.windows -or $null -eq $config.services.required.linux -or -not $config.reports.output_directory) {
        throw "Invalid toolkit configuration at '$path': service lists or report output directory are missing."
    }
    foreach ($platform in @('windows','linux')) {
        $configured = @($config.services.$platform)
        $required = @($config.services.required.$platform)
        if (@($required | Where-Object { $_ -notin $configured }).Count) { throw "Invalid toolkit configuration at '$path': required $platform services must also be monitored." }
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
        version = '2.0.1'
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
    $level = if ($Status -eq 'ERROR') { 'ERROR' } elseif ($Status -in @('WARNING','CRITICAL')) { 'WARNING' } else { 'INFO' }
    $details = if ($Errors.Count) { $Errors -join '; ' } elseif ($Warnings.Count) { $Warnings -join '; ' } else { $null }
    Write-ToolkitLog -Module $Module -Level $level -Message "Generated report $([System.IO.Path]::GetFileName($Path))" -Exception $details
}
