

# IT Operations Toolkit

A cross-platform system administration and troubleshooting toolkit built primarily with PowerShell and Bash, with Python 3 used for JSON report generation in the Linux scripts.

The project automates common IT support and system administration tasks across Windows and Linux environments, collecting system information, monitoring services and performing network diagnostics.

## Features

### Windows — PowerShell

| Module | Description |
|---|---|
| System Information | Collects OS, CPU, RAM, storage and uptime information. |
| Service Checker | Monitors Windows services and classifies their status. |
| Network Diagnostics | Inspects network adapters, IP configuration, gateway, DNS and connectivity. |

### Linux — Bash

| Module | Description |
|---|---|
| System Information | Collects OS, kernel, CPU, RAM, storage and uptime information. |
| Service Checker | Checks systemd services and their startup configuration. |
| Network Diagnostics | Inspects interfaces, gateway, DNS and network connectivity. |

## Screenshots

### Windows

**System Information**

![Windows System Information](docs/screenshots/windows-system-info.png)

**Service Checker**

![Windows Service Checker](docs/screenshots/windows-service-check.png)

**Network Diagnostics**

![Windows Network Diagnostics](docs/screenshots/windows-network-diagnostic.png)

### Linux

**System Information**

![Linux System Information](docs/screenshots/linux-system-info.png)

**Service Checker**

![Linux Service Checker](docs/screenshots/linux-service-check.png)

**Network Diagnostics**

![Linux Network Diagnostics](docs/screenshots/linux-network-diagnostic.png)

## Technologies

- PowerShell 5.1+
- Bash
- Python 3 (JSON report generation)
- Windows CIM
- systemd
- Linux networking utilities (ip, ping, getent)
- Git and GitHub

## Project Structure

```text
it-operations-toolkit/
├── windows/
│   ├── system-info.ps1
│   ├── service-check.ps1
│   └── network-diagnostic.ps1
├── linux/
│   ├── system-info.sh
│   ├── service-check.sh
│   └── network-diagnostic.sh
├── docs/
│   └── screenshots/
├── reports/
├── README.md
└── .gitignore
```

## Requirements

### Windows
- Windows PowerShell 5.1 or later.
- Network cmdlets available in the Windows environment.

### Linux
- Bash
- Python 3
- systemd
- iproute2
- iputils-ping
- Standard Linux utilities

## Usage

Clone the repository:

```bash
git clone https://github.com/Heptaniko/it-operations-toolkit.git
cd it-operations-toolkit
```

### Windows

Run from PowerShell:

```powershell
.\windows\system-info.ps1
.\windows\service-check.ps1
.\windows\network-diagnostic.ps1
```

### Linux

Run from a Linux terminal:

```bash
bash linux/system-info.sh
bash linux/service-check.sh
bash linux/network-diagnostic.sh
```

## Output

Each script generates two reports:

- **TXT:** Human-readable diagnostic report.
- **JSON:** Structured data for further processing or integration.

Generated reports are stored in the `reports/` directory and excluded from version control to avoid publishing machine-specific information.


## Validation

### Bash syntax validation

Run in a Linux terminal:

```bash
bash -n linux/*.sh
```

### PowerShell syntax validation

Run in PowerShell from the project root directory:

```powershell
$files = Get-ChildItem .\windows\*.ps1

foreach ($file in $files) {
    $tokens = $null
    $errors = $null

    [System.Management.Automation.Language.Parser]::ParseFile(
        $file.FullName,
        [ref]$tokens,
        [ref]$errors
    ) > $null

    if ($errors.Count -eq 0) {
        Write-Output "OK: $($file.Name)"
    }
    else {
        $errors
    }
}
```

## Project Goals

This project was developed to practise and demonstrate:

- Cross-platform system administration.
- Windows and Linux troubleshooting.
- Service monitoring.
- Network diagnostics.
- Shell scripting and automation.
- JSON data generation.
- Git version control.

## Disclaimer

This toolkit is intended for educational and diagnostic purposes. Results may vary depending on the operating system, permissions, network configuration and virtualized environments such as WSL2.
