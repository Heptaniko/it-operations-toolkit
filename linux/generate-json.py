
#!/usr/bin/env python3

"""
IT Operations Toolkit
Shared JSON report generator for Linux diagnostic scripts.
"""

import json
import subprocess
import sys
from datetime import datetime


def get_timestamp():
    return datetime.now().strftime("%Y-%m-%d %H:%M:%S")


def write_json(output_file, data):
    with open(output_file, "w", encoding="utf-8") as file:
        json.dump(data, file, indent=4, ensure_ascii=False)



def generate_system_report(args):
    output_file = args[0]

    disks_output = subprocess.check_output(
        [
            "df", "-h",
            "--output=source,size,used,avail,pcent",
            "-x", "tmpfs",
            "-x", "devtmpfs"
        ],
        text=True
    )

    disks = []

    for line in disks_output.strip().splitlines()[1:]:
        row = line.split()

        if len(row) >= 5 and row[0].startswith("/dev/"):
            disks.append({
                "Filesystem": row[0],
                "Size": row[1],
                "Used": row[2],
                "Available": row[3],
                "UsePercent": row[4]
            })

    data = {
        "Timestamp": get_timestamp(),
        "Hostname": args[1],
        "OperatingSystem": args[2],
        "Kernel": args[3],
        "Processor": args[4],
        "LogicalProcessors": int(args[5]),
        "RAM": args[6],
        "Uptime": args[7],
        "Disks": disks
    }

    write_json(output_file, data)



def generate_service_report(args):
    output_file = args[0]
    services = []

    for item in args[1:]:
        name, status, start_mode, result = item.split("|", 3)

        services.append({
            "Name": name,
            "Status": status,
            "StartMode": start_mode,
            "Result": result
        })

    data = {
        "Timestamp": get_timestamp(),
        "Services": services
    }

    write_json(output_file, data)


def generate_network_report(args):
    output_file = args[0]
    gateway = args[1]
    gateway_test = args[2] == "true"
    internet_test = args[3] == "true"
    dns_test = args[4] == "true"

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

    with open("/etc/resolv.conf", encoding="utf-8") as file:
        dns_servers = [
            line.split()[1]
            for line in file
            if line.startswith("nameserver") and len(line.split()) >= 2
        ]

    data = {
        "Timestamp": get_timestamp(),
        "DefaultGateway": gateway or None,
        "DNSServers": dns_servers,
        "Interfaces": interfaces,
        "ConnectivityTests": {
            "GatewayReachable": gateway_test,
            "InternetIPReachable": internet_test,
            "DNSResolution": dns_test
        }
    }

    write_json(output_file, data)


def main():
    if len(sys.argv) < 3:
        sys.exit("Usage: generate-json.py <system|services|network> <arguments>")

    mode = sys.argv[1]
    args = sys.argv[2:]

    if mode == "system":
        generate_system_report(args)
    elif mode == "services":
        generate_service_report(args)
    elif mode == "network":
        generate_network_report(args)
    else:
        sys.exit(f"Unknown report type: {mode}")


if __name__ == "__main__":
    main()
