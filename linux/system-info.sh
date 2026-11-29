#!/bin/bash

# ============================================
# IT OPERATIONS TOOLKIT
# Module: Linux System Information
# Description: Collects system diagnostics
# ============================================

# Report configuration
SCRIPT_DIRECTORY="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPORT_DIRECTORY="$SCRIPT_DIRECTORY/../reports"
TIMESTAMP=$(date +"%Y-%m-%d_%H-%M-%S")

mkdir -p "$REPORT_DIRECTORY"

REPORT_FILE="$REPORT_DIRECTORY/system-report_$TIMESTAMP.txt"
JSON_FILE="$REPORT_DIRECTORY/system-report_$TIMESTAMP.json"

# Collect system information
HOSTNAME=$(hostname)
OS=$(grep PRETTY_NAME /etc/os-release | cut -d '"' -f 2)
KERNEL=$(uname -r)
CPU=$(lscpu | grep "Model name" | cut -d ':' -f 2 | xargs)
CORES=$(nproc)
TOTAL_RAM=$(free -h | awk '/Mem:/ {print $2}')
UPTIME=$(uptime -p)

# Collect disk information
DISKS=$(df -h --output=source,size,used,avail,pcent -x tmpfs -x devtmpfs |
    awk 'NR == 1 || $1 ~ /^\/dev\//')

# Build TXT report
REPORT=$(cat <<EOF
==========================================
       LINUX SYSTEM INFORMATION
==========================================

REPORT DATE: $(date)

[SYSTEM]
Hostname: $HOSTNAME
Operating System: $OS
Kernel: $KERNEL

[HARDWARE]
CPU: $CPU
Logical Processors: $CORES
RAM: $TOTAL_RAM

[STORAGE]
$DISKS

[SYSTEM UPTIME]
Uptime: $UPTIME

==========================================
       DIAGNOSTIC COMPLETED
==========================================
EOF
)

# Display and export TXT report
echo "$REPORT"
echo "$REPORT" > "$REPORT_FILE"

# Generate JSON report
python3 - "$JSON_FILE" <<PY
import json
import subprocess
import sys
from datetime import datetime

data = {
    "Timestamp": datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
    "Hostname": "$HOSTNAME",
    "OperatingSystem": "$OS",
    "Kernel": "$KERNEL",
    "Processor": "$CPU",
    "LogicalProcessors": int("$CORES"),
    "RAM": "$TOTAL_RAM",
    "Uptime": "$UPTIME",
        "Disks": [
        {
            "Filesystem": row[0],
            "Size": row[1],
            "Used": row[2],
            "Available": row[3],
            "UsePercent": row[4]
        }
        for row in subprocess.check_output(
            ["df", "-h", "--output=source,size,used,avail,pcent", "-x", "tmpfs", "-x", "devtmpfs"],
            text=True
        ).strip().splitlines()[1:]
        if row.split()[0].startswith("/dev/")
        for row in [row.split()]
    ]
}

with open(sys.argv[1], "w") as file:
    json.dump(data, file, indent=4)
PY

echo ""
echo "TXT report saved: $REPORT_FILE"
echo "JSON report saved: $JSON_FILE"