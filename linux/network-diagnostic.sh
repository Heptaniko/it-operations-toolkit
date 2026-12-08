
#!/bin/bash

# ============================================
# IT OPERATIONS TOOLKIT
# Module: Linux Network Diagnostic
# Description: Checks network interfaces,
# gateway, internet connectivity and DNS
# ============================================

# Report configuration
SCRIPT_DIRECTORY="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$SCRIPT_DIRECTORY/common.sh"
itot_require_commands python3 date mkdir ip awk ping getent || exit $?
CONFIG_FILE="${ITOT_CONFIG:-$SCRIPT_DIRECTORY/../config/config.json}"
[[ -f "$CONFIG_FILE" ]] || CONFIG_FILE="$SCRIPT_DIRECTORY/../config/config.example.json"
REPORT_RELATIVE=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["reports"]["output_directory"])' "$CONFIG_FILE") || exit 3
REPORT_DIRECTORY="$SCRIPT_DIRECTORY/../$REPORT_RELATIVE"
TIMESTAMP=$(date +"%Y-%m-%d_%H-%M-%S-%N")

mkdir -p "$REPORT_DIRECTORY"

REPORT_FILE="$REPORT_DIRECTORY/network-report_$TIMESTAMP.txt"
JSON_FILE="$REPORT_DIRECTORY/network-report_$TIMESTAMP.json"

# Collect network information
mapfile -t NETWORK_CONFIG < <(python3 -c 'import json,sys; c=json.load(open(sys.argv[1]))["network"]; print("\n".join(c["targets"])); print("--DNS--"+c["dns_test"]); print("--TIMEOUT--"+str(c["timeout_ms"]))' "$CONFIG_FILE") || exit 3
TARGETS=()
for value in "${NETWORK_CONFIG[@]}"; do
    [[ "$value" == --DNS--* ]] && { DNS_TARGET="${value#--DNS--}"; continue; }
    [[ "$value" == --TIMEOUT--* ]] && { TIMEOUT_MS="${value#--TIMEOUT--}"; continue; }
    TARGETS+=("$value")
done
TIMEOUT=$(awk -v ms="$TIMEOUT_MS" 'BEGIN { printf "%.3f", ms / 1000 }')
INTERFACES=$(ip -brief address)
GATEWAY=$(ip route | awk '$1 == "default" {print $3; exit}')
DNS_SERVERS=$(awk '/^nameserver/ {print $2}' /etc/resolv.conf)

# Test gateway connectivity
GATEWAY_TEST="false"

if [[ -n "$GATEWAY" ]] && ping -c 2 -W "$TIMEOUT" "$GATEWAY" >/dev/null 2>&1; then
    GATEWAY_TEST="true"
fi

# Test internet connectivity
INTERNET_RESULTS=()
INTERNET_TEST="false"
for INTERNET_TARGET in "${TARGETS[@]}"; do
    RESULT="false"
    if ping -c 1 -W "$TIMEOUT" "$INTERNET_TARGET" >/dev/null 2>&1; then RESULT="true"; INTERNET_TEST="true"; fi
    INTERNET_RESULTS+=("$INTERNET_TARGET=$RESULT")
done

# Test DNS resolution
DNS_TEST="false"

if getent hosts "$DNS_TARGET" >/dev/null 2>&1; then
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
Internet targets: ${INTERNET_RESULTS[*]}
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
    "$DNS_TEST" \
    "${INTERNET_RESULTS[@]}"
GENERATOR_STATUS=$?
if [[ $GENERATOR_STATUS -ne 0 ]]; then [[ $GENERATOR_STATUS -eq 3 ]] && exit 3 || exit 2; fi

echo ""
echo "TXT report saved: $REPORT_FILE"
echo "JSON report saved: $JSON_FILE"
STATUS=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["status"])' "$JSON_FILE") || exit 2
[[ "$STATUS" == "OK" ]] || exit 1

