$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $root 'windows\report-utils.ps1')
$tempRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("itot-tests-" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tempRoot | Out-Null
$oldConfig = $env:ITOT_CONFIG
try {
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
    Write-Output 'Windows config contract and report generation: OK'
}
finally {
    $env:ITOT_CONFIG = $oldConfig
    Remove-Item -LiteralPath $tempRoot -Recurse -Force
}
