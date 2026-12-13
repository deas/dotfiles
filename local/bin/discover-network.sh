#!/usr/bin/env bash

set -euo pipefail

# Check for required tools
for tool in nmap jq xq; do
  if ! command -v "$tool" &> /dev/null; then
    echo "Error: Required tool '$tool' is not installed." >&2
    exit 1
  fi
done

# Check argument
if [ $# -ne 1 ]; then
  echo "Usage: $0 <C-Class-Subnet-CIDR> (e.g., 192.168.1.0/24)" >&2
  exit 1
fi

SUBNET="$1"

# Execute Nmap scan:
# -sn: Ping scan (disable port scan during initial host discovery)
# -sV: Probe open ports to determine service/version info
# --top-ports 1000: Scans the top 1000 common TCP ports (adjust or use -p- for all 65535)
# -oX -: Output directly to standard XML output; xq converts it to JSON (attributes become "@name")
# for jq. XML->JSON yields an object for a single child and an array for several, so arr normalizes.
JQ_ARR='def arr: if type == "array" then .[] elif . == null then empty else . end;'

nmap_xml=$(nmap -sn "$SUBNET" -oX - 2>/dev/null)

# Extract online hosts from ping scan
live_hosts=$(echo "$nmap_xml" | xq -r "$JQ_ARR"' [.nmaprun.host | arr | select(.status."@state"=="up") | .address | arr | select(."@addrtype"=="ipv4") | ."@addr"] | join(" ")')

if [ -z "$live_hosts" ]; then
  echo '{"subnet": "'"$SUBNET"'", "hosts": []}'
  exit 0
fi

# Run service discovery on discovered live hosts and export to XML
nmap -sV --top-ports 1000 $live_hosts -oX - 2>/dev/null | xq -c "$JQ_ARR"'
  [
    .nmaprun.host | arr | {
      ip: (first(.address | arr | select(."@addrtype"=="ipv4") | ."@addr") // null),
      mac: (first(.address | arr | select(."@addrtype"=="mac") | ."@addr") // null),
      vendor: (first(.address | arr | select(."@addrtype"=="mac") | ."@vendor") // null),
      hostname: (first(.hostnames | arr | .hostname | arr | ."@name") // null),
      status: .status."@state",
      services: [
        .ports | arr | .port | arr
        | select(.state."@state" == "open")
        | {
            port: (."@portid" | tonumber),
            protocol: ."@protocol",
            state: .state."@state",
            service: (.service."@name" // "unknown"),
            product: (.service."@product" // null),
            version: (.service."@version" // null),
            extra_info: (.service."@extrainfo" // null)
          }
      ]
    }
  ]
'
