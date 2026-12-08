"""Load and validate real toolkit reports for the dashboard."""

import json
from pathlib import Path

REQUIRED_FIELDS = {"toolkit", "version", "hostname", "platform", "timestamp", "module", "status", "results", "warnings", "errors"}


def validate_report(report):
    if not isinstance(report, dict):
        return False, "Report root must be a JSON object."
    missing = sorted(REQUIRED_FIELDS - report.keys())
    if missing:
        return False, f"Missing common fields: {', '.join(missing)}"
    if not isinstance(report["results"], dict) or not isinstance(report["warnings"], list) or not isinstance(report["errors"], list):
        return False, "results must be an object; warnings and errors must be arrays."
    if report["status"] not in {"OK", "WARNING", "CRITICAL", "ERROR"}:
        return False, "Unknown report status."
    return True, None


def load_reports(directory):
    """Return valid reports and per-file errors, newest first."""
    reports, errors = [], []
    root = Path(directory)
    if not root.exists():
        return reports, errors
    for path in root.glob("*.json"):
        try:
            report = json.loads(path.read_text(encoding="utf-8-sig"))
            valid, reason = validate_report(report)
            if not valid:
                errors.append(f"{path.name}: {reason}")
                continue
            report["_file"] = path.name
            reports.append(report)
        except (OSError, json.JSONDecodeError) as exc:
            errors.append(f"{path.name}: {exc}")
    reports.sort(key=lambda item: item["timestamp"], reverse=True)
    return reports, errors


def latest_by_module(reports):
    latest = {}
    for report in sorted(reports, key=lambda item: item["timestamp"]):
        latest[report["module"]] = report
    return latest


def overview_metrics(latest):
    """Return the four overview cards using the latest available reports."""
    system = latest.get("system_info", {})
    results = system.get("results", {})
    disks = results.get("disks", [])
    max_disk = max((disk.get("used_percent", 0) for disk in disks if isinstance(disk, dict)), default=None)
    return [
        ("CPU", results.get("cpu_usage_percent", results.get("cpu_usage")), "%"),
        ("RAM", results.get("ram_used_percent"), "%"),
        ("Disk", max_disk, "%"),
        ("Modules", f"{len(latest)}/3", ""),
    ]
