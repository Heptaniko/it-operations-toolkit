# IT Operations Toolkit

[![Quality checks](https://github.com/Heptaniko/it-operations-toolkit/actions/workflows/quality.yml/badge.svg?branch=master)](https://github.com/Heptaniko/it-operations-toolkit/actions/workflows/quality.yml)

Current version: **2.0.2**. See [CHANGELOG](CHANGELOG.md) for release notes.

## Version history

- **1.0.0 — 2026-11-29:** the original version of the project. It provided three native diagnostic collectors for Windows (PowerShell) and Linux (Bash), TXT and JSON reports, and documentation with anonymized examples and screenshots. Linux JSON generation used a shared Python utility.
- **2.0.0 — 2026-12-08:** added the local dashboard, a shared report contract and configuration, structured logs, automated tests and cross-platform CI. See the [full changelog](CHANGELOG.md).
- **2.0.1 — 2026-12-08:** corrected final dashboard and Linux collector issues, and validated the quality workflow on Ubuntu and Windows.
- **2.0.2 — 2026-12-16:** fixed Windows network collection on multi-adapter systems and published version-specific release notes.

**A local-first diagnostic toolkit for Windows and Linux.** Collect system health, service state and network connectivity, export consistent JSON/TXT reports, and review the latest results in a Streamlit dashboard.

The project is designed as a practical portfolio project for IT Support, Junior System Administrator and IT Operations roles. It runs checks on the computer where it is launched; it does not remotely administer devices.

## What it does

| Module | Windows | Linux | Report data |
|---|---|---|---|
| System information | PowerShell and CIM | Bash, `/proc`, `df`, Python | OS, CPU, memory, disks, uptime, user and interfaces |
| Service check | Windows service state and start mode | systemd state and enablement | Configured services, state and health result |
| Network diagnostics | Adapter/IP configuration, gateway, DNS and reachability | `ip`, `ping`, `getent` | Interfaces, gateway, DNS and connectivity results |

All JSON reports use the same top-level contract: `toolkit`, `version`, `hostname`, `platform`, `timestamp` (UTC/ISO 8601), `module`, `status`, `results`, `warnings` and `errors`. Measurements include explicit units in their field names. A failed check is recorded in the report rather than silently omitted.

See [Architecture](docs/architecture.md) for implementation choices, status semantics and the report data contract. For common setup and collector issues, use the [troubleshooting guide](docs/troubleshooting.md).

## Dashboard

The dashboard reads the real JSON reports generated on this machine. It shows the latest system metrics, module health, warnings and report history. **Run Full Diagnostic** launches the three native collectors and refreshes the data; no sample metrics are substituted for missing reports.

To preview the interface without collecting local device information, point it at the anonymized sample reports:

```powershell
$env:ITOT_REPORTS = "docs/examples/dashboard-preview"
python -m streamlit run dashboard/app.py
```

![IT Operations Toolkit dashboard](docs/screenshots/dashboard-overview.jpg)

The screenshot uses fictional, anonymized preview reports from [`docs/examples/dashboard-preview`](docs/examples/dashboard-preview/).

## Platform screenshots

These screenshots show the native collector output. Example host and service data are anonymized.

### Windows

| System information | Service check | Network diagnostics |
|---|---|---|
| ![Windows system information report](docs/screenshots/windows-system-info.png) | ![Windows service check report](docs/screenshots/windows-service-check.png) | ![Windows network diagnostics report](docs/screenshots/windows-network-diagnostic.png) |

### Linux

| System information | Service check | Network diagnostics |
|---|---|---|
| ![Linux system information report](docs/screenshots/linux-system-info.png) | ![Linux service check report](docs/screenshots/linux-service-check.png) | ![Linux network diagnostics report](docs/screenshots/linux-network-diagnostic.png) |

## Architecture

Windows uses native PowerShell collectors; Linux uses Bash collectors and a shared Python report writer. Both produce the same JSON contract for the local Streamlit dashboard. The dashboard can also launch the native collectors for its current operating system.

```mermaid
flowchart LR
    Config[Shared example configuration] --> Win[Windows PowerShell collectors]
    Config --> Linux[Linux Bash collectors]
    Linux --> Writer[Python JSON report writer]
    Win --> Reports[TXT and JSON reports]
    Writer --> Reports
    Reports --> Dashboard[Local Streamlit dashboard]
    Dashboard -->|Run diagnostics| Win
    Dashboard -->|Run diagnostics| Linux
    CI[GitHub Actions] --> Win
    CI --> Linux
```

See [the architecture notes](docs/architecture.md) for the report contract, status semantics and implementation details.

## Requirements

- Windows 10/11 with Windows PowerShell 5.1+ and Python 3.10+.
- Linux with Bash 4+, Python 3.10+, `systemd`, `iproute2`, `iputils-ping`, `getent`, GNU `df`, `lscpu`, `nproc`, `free` and `awk`.
- Python dependency for the dashboard: Streamlit. The unit tests use Python's standard library.

The cross-platform CI currently runs on GitHub-hosted Ubuntu and Windows runners. Other distributions and Windows Server versions are not claimed as tested environments.

Some system details depend on OS support and permissions. ICMP may be blocked by local or remote firewalls; a failed ping is reported as a warning and does not prove that every application protocol is unavailable.

## Quick start

Clone the repository and enter it:

```bash
git clone https://github.com/Heptaniko/it-operations-toolkit.git
cd it-operations-toolkit
```

Create your local configuration (optional; the example is used by default):

```bash
cp config/config.example.json config/config.json
```

In Windows PowerShell, use `Copy-Item config/config.example.json config/config.json` instead.

Install Streamlit and launch the dashboard:

```bash
python -m pip install -r requirements.txt
python -m streamlit run dashboard/app.py
```

`requirements.txt` installs the supported Streamlit version (`streamlit>=1.40,<2`). If you already manage dependencies in a virtual environment, you can install it directly with `python -m pip install "streamlit>=1.40,<2"`.

You can also run collectors directly.

### Windows PowerShell

```powershell
.\windows\system-info.ps1
.\windows\service-check.ps1
.\windows\network-diagnostic.ps1
```

### Linux

```bash
bash linux/system-info.sh
bash linux/service-check.sh
bash linux/network-diagnostic.sh
```

The dashboard invokes only the collectors for its current operating system. On Windows it uses `powershell`; on Linux it uses Bash.

## Configuration

Copy `config/config.example.json` to `config/config.json` and change thresholds, network targets, service lists or report output directory. The private config file is ignored by Git. Linux also accepts an alternate config path through `ITOT_CONFIG`.

`config/config.example.json` is the shared configuration contract. Both collectors validate the same required sections and threshold rules (`0 <= warning < critical <= 100`); Python unit tests and the Windows config test cover valid and invalid examples.

Thresholds are percentages. For example, `ram_warning: 80` and `ram_critical: 90` report warning at 80% and critical at 90%. The service checker reports an auto-start service that is stopped as a warning. `services.required.windows` and `services.required.linux` define which monitored services must not be disabled; disabled optional services remain informational. Review these lists for your environment to avoid false positives.

## Reports and exit codes

Reports are written to the configured output directory (`reports/` by default). Each collector creates a human-readable `.txt` report and a machine-readable `.json` report. Reports contain host-specific diagnostic information and are excluded from version control.

| Exit code | Meaning |
|---:|---|
| 0 | Checks completed without warnings |
| 1 | Checks completed and found a warning or critical condition |
| 2 | Collection or report generation failed |
| 3 | Configuration could not be read |

Each collector appends a JSON Lines event to `logs/toolkit.log` with a UTC timestamp, module, level, message and exception detail when available. Set `ITOT_LOGS` to choose another log directory. The `logs/` directory is ignored by Git.

## Quality checks

Install the development tools, then run tests and static checks:

```sh
python -m pip install -r requirements-dev.txt
python -m pytest -q
python -m unittest discover -s tests -v
ruff check config dashboard linux tests
```

On Linux, also check and lint the Bash collectors:

```sh
bash -n linux/*.sh
shellcheck --severity=error linux/*.sh tests/test_linux_common.sh
```

On Windows, run the PowerShell contract test and analyzer:

```powershell
pwsh -NoProfile -File .\tests\test_windows_config.ps1
Install-Module PSScriptAnalyzer -Scope CurrentUser -Force
Invoke-ScriptAnalyzer -Path windows -Recurse -Severity Error
```

GitHub Actions runs pytest, Ruff, unit tests, syntax checks and native collectors on Ubuntu and Windows for each push and pull request. The workflow validates module-specific JSON shapes from the reports generated by each native platform.

## Repository layout

```text
windows/                 PowerShell collectors and shared report writer
linux/                   Bash collectors and shared JSON report generator
config/                  Example configuration
dashboard/               Streamlit UI and report reader
tests/                   Automated tests
.github/workflows/       Cross-platform CI
docs/examples/           Anonymized sample reports
docs/screenshots/        Dashboard and CLI screenshots
```

## Roadmap

- Add deeper TCP and packet-loss diagnostics.
- Add event log, process and software inventory modules.
- Improve test coverage of collectors with safe mocked system commands.
- Consider multi-device inventory only after local collection and report contracts are stable.

## License

MIT. See [LICENSE](LICENSE).
