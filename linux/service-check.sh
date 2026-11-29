#!/bin/bash

# ============================================
# IT OPERATIONS TOOLKIT
# Module: Linux Service Checker
# Description: Checks the status of Linux services
# ============================================

# Report configuration
SCRIPT_DIRECTORY="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPORT_DIRECTORY="$SCRIPT_DIRECTORY/../reports"
TIMESTAMP=$(date +"%Y-%m-%d_%H-%M-%S")

mkdir -p "$REPORT_DIRECTORY"

REPORT_FILE="$REPORT_DIRECTORY/service-report_$TIMESTAMP.txt"
JSON_FILE="$REPORT_DIRECTORY/service-report_$TIMESTAMP.json"

# Services to monitor
SERVICES=("ssh" "cron" "systemd-resolved")

# Collect service information
RESULTS=()

for SERVICE in "${SERVICES[@]}"; do

    if systemctl list-unit-files "${SERVICE}.service" --no-legend 2>/dev/null | grep -q "${SERVICE}.service"; then

        STATUS=$(systemctl is-active "$SERVICE" 2>/dev/null || true)
        START_MODE=$(systemctl is-enabled "$SERVICE" 2>/dev/null || true)

        if [ "$STATUS" = "active" ]; then
            RESULT="OK"
        elif [ "$START_MODE" = "disabled" ]; then
            RESULT="DISABLED"
        elif [ "$STATUS" = "inactive" ]; then
            RESULT="INFO"
        else
            RESULT="WARNING"
        fi

    else
        STATUS="Not Found"
        START_MODE="Unknown"
        RESULT="UNKNOWN"
    fi

    RESULTS+=("$SERVICE|$STATUS|$START_MODE|$RESULT")

done

# Display results
echo ""
echo "LINUX SERVICE DIAGNOSTICS"
echo "=========================================="
printf "%-22s %-12s %-15s %-10s\n" "SERVICE" "STATUS" "START MODE" "RESULT"

for ITEM in "${RESULTS[@]}"; do
    IFS='|' read -r SERVICE STATUS START_MODE RESULT <<< "$ITEM"

    printf "%-22s %-12s %-15s %-10s\n" \
        "$SERVICE" "$STATUS" "$START_MODE" "$RESULT"
done

# Generate TXT report
{
    echo "LINUX SERVICE DIAGNOSTICS"
    echo "Date: $(date)"
    echo ""

    printf "%-22s %-12s %-15s %-10s\n" "SERVICE" "STATUS" "START MODE" "RESULT"

    for ITEM in "${RESULTS[@]}"; do
        IFS='|' read -r SERVICE STATUS START_MODE RESULT <<< "$ITEM"

        printf "%-22s %-12s %-15s %-10s\n" \
            "$SERVICE" "$STATUS" "$START_MODE" "$RESULT"
    done
} > "$REPORT_FILE"

# Generate JSON report
python3 - "$JSON_FILE" "${RESULTS[@]}" <<'PY'
import json
import sys
from datetime import datetime

services = []

for item in sys.argv[2:]:
    name, status, start_mode, result = item.split("|", 3)

    services.append({
        "Name": name,
        "Status": status,
        "StartMode": start_mode,
        "Result": result
    })

data = {
    "Timestamp": datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
    "Services": services
}

with open(sys.argv[1], "w") as file:
    json.dump(data, file, indent=4)
PY

echo ""
echo "TXT report saved: $REPORT_FILE"
echo "JSON report saved: $JSON_FILE"