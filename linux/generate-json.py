#!/usr/bin/env python3
"""Shared, versioned JSON report writer for the Linux collectors."""

import json
import os
import socket
import subprocess
import sys
import time
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from config.settings import load_config, threshold_status  # noqa: E402


def make_report(module, status, results, warnings=None, errors=None):
    return {
        "toolkit": "IT Operations Toolkit",
        "version": "2.0.1",
        "hostname": socket.gethostname(),
        "platform": "Linux",
        "timestamp": datetime.now(timezone.utc).isoformat(timespec="seconds").replace("+00:00", "Z"),
        "module": module,
        "status": status,
        "results": results,
        "warnings": warnings or [],
        "errors": errors or [],
    }


def log_event(module, level, message, exception=None):
    log_dir = Path(os.environ.get("ITOT_LOGS", ROOT / "logs"))
    log_dir.mkdir(parents=True, exist_ok=True)
    event = {
        "timestamp": datetime.now(timezone.utc).isoformat(timespec="seconds").replace("+00:00", "Z"),
        "module": module,
        "level": level,
        "message": message,
        "exception": exception,
    }
    with (log_dir / "toolkit.log").open("a", encoding="utf-8") as file:
        file.write(json.dumps(event, ensure_ascii=False) + "\n")


def write(path, module, status, results, warnings=None, errors=None):
    target = Path(path)
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(json.dumps(make_report(module, status, results, warnings, errors), indent=2), encoding="utf-8")
    level = "ERROR" if status == "ERROR" else "WARNING" if status in ("WARNING", "CRITICAL") else "INFO"
    details = errors or warnings or []
    log_event(module, level, f"Generated report {target.name}", "; ".join(details) if details else None)


def system(args):
    output, hostname, os_name, kernel, cpu, cores, total_ram, uptime = args
    disks = []
    errors = []
    try:
        raw = subprocess.check_output(["df", "-B1", "--output=source,size,used,avail,pcent", "-x", "tmpfs", "-x", "devtmpfs"], text=True)
        for line in raw.splitlines()[1:]:
            row = line.split()
            if len(row) >= 5 and row[0].startswith("/dev/"):
                disks.append({"drive": row[0], "total_bytes": int(row[1]), "used_bytes": int(row[2]), "free_bytes": int(row[3]), "used_percent": int(row[4].rstrip("%"))})
    except (OSError, subprocess.SubprocessError, ValueError) as exc:
        errors.append(f"Storage collection failed: {exc}")
    config = load_config().get("monitoring", {})
    def cpu_sample():
        values = list(map(int, Path("/proc/stat").read_text().splitlines()[0].split()[1:]))
        return sum(values), values[3] + (values[4] if len(values) > 4 else 0)
    try:
        total_a, idle_a = cpu_sample()
        time.sleep(0.15)
        total_b, idle_b = cpu_sample()
        cpu_percent = round(100 * (1 - (idle_b - idle_a) / max(1, total_b - total_a)), 1)
    except (OSError, ValueError, IndexError):
        cpu_percent = None
        errors.append("CPU usage is unavailable: failed to read /proc/stat.")
    ram_total = None
    ram_available = None
    try:
        for line in Path("/proc/meminfo").read_text().splitlines():
            if line.startswith("MemTotal:"):
                ram_total = int(line.split()[1]) * 1024
            elif line.startswith("MemAvailable:"):
                ram_available = int(line.split()[1]) * 1024
        ram_percent = round((ram_total - ram_available) * 100 / ram_total, 1) if ram_total else None
    except (OSError, ValueError):
        ram_percent = None
        errors.append("Memory usage is unavailable: failed to read /proc/meminfo.")
    thresholds = (("cpu", cpu_percent), ("ram", ram_percent), ("disk", max((d["used_percent"] for d in disks), default=None)))
    warnings = []
    critical = False
    for metric, value in thresholds:
        if value is None:
            continue
        warning = config.get(f"{metric}_warning", 80)
        limit = config.get(f"{metric}_critical", 90)
        level = threshold_status(value, warning, limit)
        if level == "CRITICAL":
            warnings.append(f"{metric.upper()} usage is {value}% (critical threshold {limit}%).")
            critical = True
        elif level == "WARNING":
            warnings.append(f"{metric.upper()} usage is {value}% (warning threshold {warning}%).")
    try:
        network = []
        for line in subprocess.check_output(["ip", "-brief", "address"], text=True).splitlines():
            fields = line.split()
            if fields:
                network.append({"interface": fields[0], "addresses": fields[2:]})
    except (OSError, subprocess.SubprocessError) as exc:
        network = []
        errors.append(f"Network interface collection failed: {exc}")
    try:
        manufacturer = Path("/sys/devices/virtual/dmi/id/sys_vendor").read_text().strip()
        model = Path("/sys/devices/virtual/dmi/id/product_name").read_text().strip()
    except OSError:
        manufacturer, model = None, None
    try:
        uptime_seconds = float(Path("/proc/uptime").read_text().split()[0])
    except (OSError, ValueError, IndexError) as exc:
        uptime_seconds = None
        errors.append(f"Uptime collection failed: {exc}")
    status = "ERROR" if errors else "CRITICAL" if critical else "WARNING" if warnings else "OK"
    write(output, "system_info", status, {
        "operating_system": os_name, "kernel": kernel, "manufacturer": manufacturer, "model": model,
        "cpu_model": cpu, "cpu_usage_percent": cpu_percent, "logical_processors": int(cores), "current_user": os.environ.get("USER"),
        "ram_total_bytes": ram_total, "ram_free_bytes": ram_available, "ram_used_percent": ram_percent, "uptime_seconds": uptime_seconds,
        "disks": disks, "network_interfaces": network,
    }, warnings, errors)


def services(args):
    output, *items = args
    required = set(load_config()["services"]["required"]["linux"])
    rows = []
    for item in items:
        name, state, start_mode, result = item.split("|", 3)
        if result == "DISABLED" and name in required:
            result = "WARNING"
        rows.append({"name": name, "state": state, "start_mode": start_mode, "result": result})
    status = "ERROR" if any(x["result"] == "ERROR" for x in rows) else "CRITICAL" if any(x["result"] == "CRITICAL" for x in rows) else "WARNING" if any(x["result"] in ("WARNING", "UNKNOWN") for x in rows) else "OK"
    warnings = [f"Service {row['name']} result: {row['result']}" for row in rows if row["result"] in ("WARNING", "UNKNOWN")]
    errors = [f"Service {row['name']} could not be queried" for row in rows if row["result"] == "ERROR"]
    write(output, "service_check", status, {"services": rows}, warnings, errors)


def network(args):
    output, gateway, gateway_test, internet_test, dns_test, *target_results = args
    try:
        interfaces = []
        for line in subprocess.check_output(["ip", "-brief", "address"], text=True).splitlines():
            fields = line.split()
            if fields:
                interfaces.append({"name": fields[0], "status": fields[1] if len(fields) > 1 else "unknown", "addresses": fields[2:]})
    except (OSError, subprocess.SubprocessError):
        interfaces = []
    try:
        dns_servers = [line.split()[1] for line in Path("/etc/resolv.conf").read_text().splitlines() if line.startswith("nameserver ")]
    except OSError:
        dns_servers = []
    checks = {"gateway_reachable": gateway_test == "true", "internet_ip_reachable": internet_test == "true", "dns_resolution": dns_test == "true"}
    internet_targets = [{"target": item.rsplit("=", 1)[0], "reachable": item.rsplit("=", 1)[1] == "true"} for item in target_results]
    failed = [name for name, passed in checks.items() if not passed]
    write(output, "network_diagnostic", "WARNING" if failed else "OK", {"default_gateway": gateway or None, "dns_servers": dns_servers, "interfaces": interfaces, "internet_targets": internet_targets, "connectivity_tests": checks}, [f"Check failed: {name}" for name in failed])


def main():
    if len(sys.argv) < 3 or sys.argv[1] not in {"system", "services", "network"}:
        raise SystemExit("Usage: generate-json.py <system|services|network> <arguments>")
    {"system": system, "services": services, "network": network}[sys.argv[1]](sys.argv[2:])


if __name__ == "__main__":
    try:
        main()
    except ValueError as exc:
        print(f"Invalid configuration: {exc}", file=sys.stderr)
        log_event(sys.argv[1] if len(sys.argv) > 1 else "configuration", "ERROR", "Invalid configuration", str(exc))
        raise SystemExit(3)
    except (OSError, IndexError) as exc:
        print(f"Report generation failed: {exc}", file=sys.stderr)
        log_event(sys.argv[1] if len(sys.argv) > 1 else "report_generation", "ERROR", "Report generation failed", str(exc))
        raise SystemExit(2)
