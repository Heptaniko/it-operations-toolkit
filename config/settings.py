"""Dependency-free validation and loading for the shared toolkit config."""

import json
import os
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
EXAMPLE_PATH = ROOT / "config" / "config.example.json"
LOCAL_PATH = ROOT / "config" / "config.json"


def validate_config(config):
    if not isinstance(config, dict):
        raise ValueError("configuration root must be an object")
    try:
        monitoring = config["monitoring"]
        for metric in ("cpu", "ram", "disk"):
            warning = monitoring[f"{metric}_warning"]
            critical = monitoring[f"{metric}_critical"]
            validate_thresholds(warning, critical, metric)
        network = config["network"]
        if not isinstance(network["targets"], list) or not network["targets"] or not all(isinstance(item, str) and item for item in network["targets"]):
            raise ValueError("network.targets must contain at least one non-empty host")
        if not isinstance(network["dns_test"], str) or not network["dns_test"]:
            raise ValueError("network.dns_test must be a non-empty host")
        if not isinstance(network["timeout_ms"], int) or isinstance(network["timeout_ms"], bool) or network["timeout_ms"] < 1:
            raise ValueError("network.timeout_ms must be a positive integer")
        for platform in ("windows", "linux"):
            services = config["services"][platform]
            if not isinstance(services, list) or not services or not all(isinstance(item, str) and item for item in services):
                raise ValueError(f"services.{platform} must contain at least one service name")
            required = config["services"]["required"][platform]
            if not isinstance(required, list) or not all(isinstance(item, str) and item for item in required):
                raise ValueError(f"services.required.{platform} must be a list of service names")
            if not set(required).issubset(services):
                raise ValueError(f"services.required.{platform} must be a subset of services.{platform}")
        reports = config["reports"]
        if not isinstance(reports["output_directory"], str) or not reports["output_directory"]:
            raise ValueError("reports.output_directory must be a non-empty path")
    except (KeyError, TypeError) as exc:
        raise ValueError(f"missing or malformed configuration field: {exc}") from exc
    return config


def load_config(path=None):
    configured = path or os.environ.get("ITOT_CONFIG")
    target = Path(configured) if configured else (LOCAL_PATH if LOCAL_PATH.exists() else EXAMPLE_PATH)
    try:
        config = json.loads(target.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        raise ValueError(f"invalid configuration at {target}: {exc}") from exc
    return validate_config(config)


def threshold_status(value, warning, critical):
    """Classify a percentage with the contract's inclusive boundaries."""
    validate_thresholds(warning, critical)
    if value is None:
        return "UNKNOWN"
    if value >= critical:
        return "CRITICAL"
    if value >= warning:
        return "WARNING"
    return "OK"


def validate_thresholds(warning, critical, name="metric"):
    for label, value in (("warning", warning), ("critical", critical)):
        if not isinstance(value, (int, float)) or isinstance(value, bool):
            raise ValueError(f"{name}_{label} must be numeric")
    if not (0 <= warning < critical <= 100):
        raise ValueError(f"{name} thresholds must satisfy 0 <= warning < critical <= 100")
