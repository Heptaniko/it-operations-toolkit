#!/bin/bash

# ============================================
# IT OPERATIONS TOOLKIT
# Module: Linux System Information
# Description: Collects system diagnostics
# ============================================

# Report configuration
SCRIPT_DIRECTORY="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$SCRIPT_DIRECTORY/common.sh"
itot_require_commands python3 date mkdir hostname grep cut uname lscpu nproc free uptime df awk || exit $?
CONFIG_FILE="${ITOT_CONFIG:-$SCRIPT_DIRECTORY/../config/config.json}"
[[ -f "$CONFIG_FILE" ]] || CONFIG_FILE="$SCRIPT_DIRECTORY/../config/config.example.json"
REPORT_RELATIVE=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["reports"]["output_directory"])' "$CONFIG_FILE") || exit 3
REPORT_DIRECTORY="$SCRIPT_DIRECTORY/../$REPORT_RELATIVE"
TIMESTAMP=$(date +"%Y-%m-%d_%H-%M-%S-%N")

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
python3 "$SCRIPT_DIRECTORY/generate-json.py" \
    system \
    "$JSON_FILE" \
    "$HOSTNAME" \
    "$OS" \
    "$KERNEL" \
    "$CPU" \
    "$CORES" \
    "$TOTAL_RAM" \
    "$UPTIME"
GENERATOR_STATUS=$?
if [[ $GENERATOR_STATUS -ne 0 ]]; then [[ $GENERATOR_STATUS -eq 3 ]] && exit 3 || exit 2; fi

echo ""
echo "TXT report saved: $REPORT_FILE"
echo "JSON report saved: $JSON_FILE"
STATUS=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["status"])' "$JSON_FILE") || exit 2
[[ "$STATUS" == "ERROR" ]] && exit 2
[[ "$STATUS" == "OK" ]] || exit 1
