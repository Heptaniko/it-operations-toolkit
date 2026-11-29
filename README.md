
# IT Operations Toolkit

A cross-platform IT operations toolkit built with PowerShell and Bash to automate basic system administration and troubleshooting tasks on Windows and Linux.

## Project Overview

This project provides a collection of scripts designed to assist with common IT support and system administration tasks.

The toolkit collects system information, checks service status, and performs basic network diagnostics. Each script generates reports in both TXT and JSON formats.

## Features

### Windows (PowerShell)

- **System Information:** Collects operating system, hardware, memory, storage and uptime information.
- **Service Check:** Monitors selected Windows services and reports their status.
- **Network Diagnostics:** Checks network adapters, IP configuration, gateway reachability, internet connectivity and DNS resolution.

### Linux (Bash)

- **System Information:** Collects operating system, kernel, CPU, memory, storage and uptime information.
- **Service Check:** Monitors selected systemd services and reports their status.
- **Network Diagnostics:** Inspects network interfaces, default gateway, DNS configuration and connectivity.

## Technologies

- PowerShell
- Bash
- Python 3
- Linux command-line utilities
- Windows Management Instrumentation (CIM)
- systemd
- Git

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

### Linux
- Bash
- Python 3
- systemd
- Standard Linux utilities such as `ip`, `ping`, `df`, `free` and `systemctl`.

## Usage

Clone the repository:

```bash
git clone <repository-url>
cd it-operations-toolkit
```

### Windows

Run the scripts from PowerShell:

```powershell
.\windows\system-info.ps1
.\windows\service-check.ps1
.\windows\network-diagnostic.ps1
```

### Linux

Run the scripts from a terminal:

```bash
bash linux/system-info.sh
bash linux/service-check.sh
bash linux/network-diagnostic.sh
```

## Reports

Each script generates:

- A human-readable TXT report.
- A structured JSON report.

Reports are saved in the `reports/` directory.

Generated reports are excluded from version control to avoid publishing machine-specific information.

## Testing

The Bash scripts can be checked for syntax errors with:

```bash
bash -n linux/*.sh
```

## Project Goals

This project was developed to practise and demonstrate practical skills in:

- IT support and troubleshooting.
- Windows and Linux system administration.
- Service monitoring.
- Network diagnostics.
- Shell scripting and automation.
- Structured data generation with JSON.
- Git and version control.

## Disclaimer

This toolkit is intended for educational and diagnostic purposes. Network connectivity results may vary depending on the operating system, network configuration and virtualized environments such as WSL2.
