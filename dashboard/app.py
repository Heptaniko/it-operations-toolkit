"""Streamlit dashboard that reads generated reports from this machine."""

import json
import os
import subprocess
import sys
from pathlib import Path

import streamlit as st

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from dashboard.data import latest_by_module, load_reports, overview_metrics  # noqa: E402

if os.environ.get("ITOT_REPORTS"):
    REPORT_DIR = Path(os.environ["ITOT_REPORTS"])
else:
    config_path = ROOT / "config" / "config.json"
    if not config_path.exists():
        config_path = ROOT / "config" / "config.example.json"
    try:
        output_dir = json.loads(config_path.read_text(encoding="utf-8"))["reports"]["output_directory"]
        REPORT_DIR = Path(output_dir)
        if not REPORT_DIR.is_absolute():
            REPORT_DIR = ROOT / REPORT_DIR
    except (OSError, ValueError, KeyError, TypeError):
        REPORT_DIR = ROOT / "reports"
MODULES = {
    "System information": "system_info",
    "Service check": "service_check",
    "Network diagnostics": "network_diagnostic",
}


def run_diagnostics():
    scripts = ["system-info", "service-check", "network-diagnostic"]
    logs = []
    for name in scripts:
        path = ROOT / ("windows" if os.name == "nt" else "linux") / (name + (".ps1" if os.name == "nt" else ".sh"))
        command = ["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", str(path)] if os.name == "nt" else ["bash", str(path)]
        completed = subprocess.run(command, cwd=ROOT, text=True, capture_output=True, timeout=180, check=False)
        logs.append(f"$ {' '.join(command)}\n{completed.stdout}\n{completed.stderr}".strip())
        if completed.returncode not in (0, 1):
            raise RuntimeError(f"{name} exited with code {completed.returncode}: {completed.stderr.strip()}")
    return "\n\n".join(logs)


st.set_page_config(page_title="IT Operations Toolkit", page_icon="🛠️", layout="wide")
st.title("IT Operations Toolkit")
st.caption("Local diagnostics dashboard · report data comes from the toolkit scripts on this device")

with st.sidebar:
    st.subheader("Diagnostics")
    if st.button("Run Full Diagnostic", type="primary", use_container_width=True):
        with st.spinner("Running system, service and network checks…"):
            try:
                st.session_state["run_log"] = run_diagnostics()
                st.success("Diagnostic run finished")
            except Exception as exc:  # surfaced to the operator; details remain local
                st.error(str(exc))
    st.caption(f"Reports: `{REPORT_DIR}`")

reports, errors = load_reports(REPORT_DIR)
latest = latest_by_module(reports)
system = latest.get("system_info", {})
results = system.get("results", {})

st.subheader(system.get("hostname", "No system report yet"))
st.caption(" · ".join(filter(None, [system.get("platform"), results.get("operating_system"), f"Last scan: {system.get('timestamp', '—')}" if system else "Run a diagnostic to populate this dashboard"])))
cards = st.columns(4)
for col, (label, value, suffix) in zip(cards, overview_metrics(latest)):
    col.metric(label, f"{value}{suffix}" if value is not None else "—")

st.subheader("Module status")
cols = st.columns(3)
for col, (label, module) in zip(cols, MODULES.items()):
    report = latest.get(module)
    col.metric(label, report["status"] if report else "No data", report.get("timestamp") if report else None)
    if report and (report["warnings"] or report["errors"]):
        for item in report["warnings"] + report["errors"]:
            col.caption(f"• {item}")

with st.expander("System details"):
    if system:
        st.json(results)
    else:
        st.info("No system report found. Run a diagnostic to collect live data.")

with st.expander("Recent reports"):
    if reports:
        columns = ["Module", "Status", "Host", "Platform", "Timestamp (UTC)", "File"]
        rows = [[r["module"], r["status"], r["hostname"], r["platform"], r["timestamp"], r["_file"]] for r in reports]

        def escape_cell(value):
            return str(value).replace("|", "\\|").replace("<", "&lt;").replace(">", "&gt;").replace("\n", " ")

        table = ["| " + " | ".join(columns) + " |", "| " + " | ".join("---" for _ in columns) + " |"]
        table.extend("| " + " | ".join(escape_cell(value) for value in row) + " |" for row in rows)
        st.markdown("\n".join(table))
    else:
        st.info("Reports will appear here after running the toolkit scripts.")

if errors:
    with st.expander(f"Skipped invalid reports ({len(errors)})"):
        st.warning("\n".join(errors))
if st.session_state.get("run_log"):
    with st.expander("Latest run output"):
        st.code(st.session_state["run_log"], language="text")
