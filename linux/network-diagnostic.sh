
#!/bin/bash

# ============================================
# IT OPERATIONS TOOLKIT
# Module: Linux Network Diagnostic
# Description: Checks network interfaces,
# gateway, internet connectivity and DNS
# ============================================

# Report configuration
SCRIPT_DIRECTORY="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPORT_DIRECTORY="$SCRIPT_DIRECTORY/../reports"
TIMESTAMP=$(date +"%Y-%m-%d_%H-%M-%S")

mkdir -p "$REPORT_DIRECTORY"

REPORT_FILE="$REPORT_DIRECTORY/network-report_$TIMESTAMP.txt"
JSON_FILE="$REPORT_DIRECTORY/network-report_$TIMESTAMP.json"

# Collect network information
INTERFACES=$(ip -brief address)
GATEWAY=$(ip route | awk '$1 == "default" {print $3; exit}')
DNS_SERVERS=$(awk '/^nameserver/ {print $2}' /etc/resolv.conf)

# Test gateway connectivity
GATEWAY_TEST="false"

if [[ -n "$GATEWAY" ]] && ping -c 2 -W 2 "$GATEWAY" >/dev/null 2>&1; then
    GATEWAY_TEST="true"
fi

# Test internet connectivity
INTERNET_TEST="false"

if ping -c 2 -W 2 1.1.1.1 >/dev/null 2>&1; then
    INTERNET_TEST="true"
fi

# Test DNS resolution
DNS_TEST="false"

if getent hosts google.com >/dev/null 2>&1; then
    DNS_TEST="true"
fi

# Build TXT report
REPORT=$(cat <<EOF
==========================================
         LINUX NETWORK DIAGNOSTIC
==========================================

REPORT DATE: $(date)

[NETWORK INTERFACES]
$INTERFACES

[DEFAULT GATEWAY]
${GATEWAY:-Not found}

[DNS SERVERS]
${DNS_SERVERS:-Not found}

[CONNECTIVITY TESTS]
Gateway reachable: $GATEWAY_TEST
Internet IP reachable: $INTERNET_TEST
DNS resolution: $DNS_TEST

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
    network \
    "$JSON_FILE" \
    "$GATEWAY" \
    "$GATEWAY_TEST" \
    "$INTERNET_TEST" \
    "$DNS_TEST"

echo ""
echo "TXT report saved: $REPORT_FILE"
echo "JSON report saved: $JSON_FILE"

