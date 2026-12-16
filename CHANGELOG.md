# Changelog

## [2.0.2] - 2026-12-16

### Fixed

- Fixed Windows network collection on systems with multiple active network adapters.
- Updated report metadata, example configuration and dashboard preview reports to version 2.0.2.
- Restricted GitHub release publishing to version tags and scoped release notes to the matching changelog section.

## [2.0.1] - 2026-12-08

### Fixed

- Corrected dashboard lint findings and the Linux network collector shebang.
- Confirmed native collectors, report contracts and quality checks pass on Ubuntu and Windows.

## [2.0.0] - 2026-12-08

### Added

- Local Streamlit dashboard for the latest system, service and network reports, with a full-diagnostic action.
- Shared JSON report envelope across Windows and Linux with UTC timestamps, status, warnings and errors.
- Configurable CPU, memory and disk thresholds, network targets, service lists and report output folder.
- Structured JSON Lines logging to `logs/toolkit.log` with UTC timestamp, module, severity, message and exception details.
- Automated Python tests and PowerShell contract checks, plus GitHub Actions jobs that run native collectors on Ubuntu and Windows.
- Shared required-service policy, consistent Linux dependency checks, and explicit error reporting for failed system metric collection.
- Cross-platform validation of system and network report shapes, with unit tests for required/optional services and collector failures.
- Ruff, pytest, ShellCheck and PSScriptAnalyzer checks in the quality workflow.
- Anonymized preview reports and a real dashboard screenshot.

### Changed

- Normalized Bash scripts to LF and added `.gitattributes` to preserve Linux line endings.
- Standardized collector exit codes and error reports.
- Reworked the README with setup, configuration, dashboard preview and quality-check instructions.

### Scope

- This release runs diagnostics locally on one machine. Remote fleet management, a central API/database, and additional event-log, process and software-inventory modules remain future work.

## [1.0.0] - 2026-11-29

### Initial release

- First version of IT Operations Toolkit, created as a cross-platform system administration and troubleshooting project.
- Native Windows collectors written in PowerShell for system information, service checks and network diagnostics.
- Linux collectors written in Bash for the same three diagnostic areas, with a shared Python utility for JSON report generation.
- Human-readable TXT and structured JSON reports, with anonymized examples and screenshots in the documentation.
- Setup, requirements, project structure and validation instructions in the README.
