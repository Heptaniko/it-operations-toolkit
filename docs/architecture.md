# Architecture

IT Operations Toolkit runs collectors locally on the machine being diagnosed. It does not use a server, remote agent or database.

## Platform-specific collection

- Windows uses PowerShell and Windows CIM/Networking cmdlets, which expose native Windows services, hardware and network configuration.
- Linux uses Bash to orchestrate native system tools and Python to normalize, validate and write JSON reports.
- The dashboard is a local Streamlit application. It reads report files and invokes only collectors for the current operating system.

This keeps collection close to the operating system while sharing a stable report envelope and configuration contract.

## Report contract

Every JSON report has `toolkit`, `version`, `hostname`, `platform`, `timestamp`, `module`, `status`, `results`, `warnings` and `errors`. Timestamps use UTC ISO 8601. Status is one of `OK`, `WARNING`, `CRITICAL` or `ERROR`.

System measurements use explicit units: uptime in seconds, memory and storage in bytes, and percentage values with `_percent` names. Disk entries use `drive`, `total_bytes`, `used_bytes`, `free_bytes` and `used_percent`. Network interfaces use structured objects instead of presentation text. The integration validator checks these module-specific shapes on both CI operating systems.

Warnings describe completed checks that found a condition to review. Errors identify data the collector could not obtain or a failed collection step; affected reports carry `ERROR` rather than implying a healthy result. Exit code 0 means no warnings, 1 means warnings/critical results, 2 means collection/report failure, and 3 means invalid configuration.

## Configuration and service policy

`config/config.example.json` is the shared source of truth for thresholds, network targets, timeout, service lists and report directory. Both Python and PowerShell validate it. Services listed under `services.required` are expected to be enabled; a disabled optional service is informational, while a disabled required service raises a warning.

## Logs and privacy

Collectors append structured JSON Lines events to `logs/toolkit.log`. Reports and local configuration are excluded from Git because they contain machine-specific inventory and network information. The checked-in sample reports use anonymized or fictional data.
