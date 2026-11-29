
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
python3 - "$JSON_FILE" "$GATEWAY" "$GATEWAY_TEST" "$INTERNET_TEST" "$DNS_TEST" <<'PY'
import json
import subprocess
import sys
from datetime import datetime

interfaces_output = subprocess.check_output(
    ["ip", "-brief", "address"],
    text=True
)

interfaces = []

for line in interfaces_output.strip().splitlines():
    parts = line.split()

    if len(parts) >= 2:
        interfaces.append({
            "Name": parts[0],
            "State": parts[1],
            "Addresses": parts[2:]
        })

with open("/etc/resolv.conf") as file:
    dns_servers = [
        line.split()[1]
        for line in file
        if line.startswith("nameserver")
    ]

data = {
    "Timestamp": datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
    "DefaultGateway": sys.argv[2] or None,
    "DNSServers": dns_servers,
    "Interfaces": interfaces,
    "ConnectivityTests": {
        "GatewayReachable": sys.argv[3] == "true",
        "InternetIPReachable": sys.argv[4] == "true",
        "DNSResolution": sys.argv[5] == "true"
    }
}

with open(sys.argv[1], "w") as file:
    json.dump(data, file, indent=4)
PY

echo ""
echo "TXT report saved: $REPORT_FILE"
echo "JSON report saved: $JSON_FILE"

