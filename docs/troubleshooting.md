# Troubleshooting

## Dashboard does not start

Use Python 3.10 or later, install the project dependencies with `python -m pip install -r requirements.txt`, then launch `python -m streamlit run dashboard/app.py` from the repository root.

## Linux collector reports a missing command

Install the command named in the error. The collectors require Bash 4+, Python 3, `systemd` for service checks, `ip` and `ping` for network checks, and GNU system utilities including `df`, `lscpu`, `nproc`, `free` and `awk` for system inventory.

## Network check reports a warning

The configured network targets are tested with ICMP. Firewalls may block ping while allowing application traffic. Check `network.targets`, `network.dns_test` and `network.timeout_ms` in the local configuration, then compare the gateway, target and DNS results in the JSON report.

## A service is missing or disabled

Service names vary by distribution and installation. Update the platform-specific service list in the local configuration. Place only services that must be enabled in `services.required`; disabled optional services are reported as informational.

## Configuration is rejected

Copy `config/config.example.json` to `config/config.json`, retain all required sections, and ensure each warning threshold is lower than its critical threshold. Required service names must also exist in the corresponding monitored service list.

## Exit code is non-zero

Read `errors` and `warnings` in the JSON report and the matching event in `logs/toolkit.log`. Code 1 means checks completed with a warning/critical result; code 2 means collection or report generation failed; code 3 means configuration could not be loaded or validated.
