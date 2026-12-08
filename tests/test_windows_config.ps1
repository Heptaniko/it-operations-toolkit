$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $root 'windows\report-utils.ps1')
$tempRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("itot-tests-" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tempRoot | Out-Null
$oldConfig = $env:ITOT_CONFIG
$oldLogs = $env:ITOT_LOGS
try {
    $env:ITOT_LOGS = $tempRoot
    $validConfig = Get-ToolkitConfig
    if ($validConfig.monitoring.ram_warning -ge $validConfig.monitoring.ram_critical) {
        throw 'Example configuration threshold contract failed.'
    }

    $invalidPath = Join-Path $tempRoot 'invalid.json'
    $invalidConfig = Get-Content -Raw (Join-Path $root 'config\config.example.json') | ConvertFrom-Json
    $invalidConfig.monitoring.ram_warning = 95
    $invalidConfig | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $invalidPath -Encoding UTF8
    $env:ITOT_CONFIG = $invalidPath
    $rejected = $false
    try { Get-ToolkitConfig | Out-Null } catch { $rejected = $true }
    if (-not $rejected) { throw 'Invalid threshold configuration was accepted.' }

    $invalidRequiredPath = Join-Path $tempRoot 'invalid-required-service.json'
    $invalidRequired = Get-Content -Raw (Join-Path $root 'config\config.example.json') | ConvertFrom-Json
    $invalidRequired.services.required.windows += 'not-monitored'
    $invalidRequired | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $invalidRequiredPath -Encoding UTF8
    $env:ITOT_CONFIG = $invalidRequiredPath
    $rejected = $false
    try { Get-ToolkitConfig | Out-Null } catch { $rejected = $true }
    if (-not $rejected) { throw 'A required service missing from the monitored list was accepted.' }

    $reportPath = Join-Path $tempRoot 'report.json'
    $env:ITOT_CONFIG = $null
    Write-ToolkitReport -Path $reportPath -Module 'system_info' -Status 'WARNING' -Results @{ cpu_usage_percent = 85 } -Warnings @('CPU threshold reached')
    $report = Get-Content -Raw $reportPath | ConvertFrom-Json
    foreach ($field in @('toolkit','version','hostname','platform','timestamp','module','status','results','warnings','errors')) {
        if ($null -eq $report.PSObject.Properties[$field]) { throw "Missing common report field: $field" }
    }
    $errorReportPath = Join-Path $tempRoot 'error-report.json'
    Write-ToolkitReport -Path $errorReportPath -Module 'network_diagnostic' -Status 'ERROR' -Results @{} -Errors @('Simulated collection failure')
    $errorReport = Get-Content -Raw $errorReportPath | ConvertFrom-Json
    if ($errorReport.status -ne 'ERROR' -or $errorReport.errors.Count -ne 1) { throw 'Error reports must preserve the shared schema.' }
    $events = @(Get-Content -LiteralPath (Join-Path $tempRoot 'toolkit.log') | ForEach-Object { $_ | ConvertFrom-Json })
    if ($events.Count -lt 3 -or $events[0].level -ne 'ERROR' -or $events[1].level -ne 'WARNING' -or $events[2].level -ne 'ERROR') {
        throw 'Structured log entries did not preserve the expected levels.'
    }
    Write-Output 'Windows config, report and structured logging: OK'
}
finally {
    $env:ITOT_CONFIG = $oldConfig
    $env:ITOT_LOGS = $oldLogs
    Remove-Item -LiteralPath $tempRoot -Recurse -Force
}
