#!/usr/bin/env bash

set -Eeuo pipefail

BRIDGE="vmbr1"
BRIDGE_ADDRESS="172.16.0.1/16"
INTERFACES_FILE="/etc/network/interfaces"
BEGIN_MARKER="# BEGIN create-network.sh: vmbr1"
END_MARKER="# END create-network.sh: vmbr1"

if (( EUID != 0 )); then
    echo "Run this script as root (for example: sudo $0)." >&2
    exit 1
fi

if [[ ! -f "$INTERFACES_FILE" ]]; then
    echo "Proxmox network configuration not found: $INTERFACES_FILE" >&2
    exit 1
fi

for command in ifquery ifreload; do
    if ! command -v "$command" >/dev/null 2>&1; then
        echo "Required Proxmox command not found: $command" >&2
        exit 1
    fi
done

if grep -Fqx "$BEGIN_MARKER" "$INTERFACES_FILE"; then
    if ! grep -Fqx "$END_MARKER" "$INTERFACES_FILE"; then
        echo "Incomplete vmbr1 configuration block in $INTERFACES_FILE" >&2
        exit 1
    fi
    echo "vmbr1 configuration is already present; applying network configuration..."
    ifreload -a
    exit 0
fi

if grep -Fqx "$END_MARKER" "$INTERFACES_FILE"; then
    echo "Incomplete vmbr1 configuration block in $INTERFACES_FILE" >&2
    exit 1
fi

if ifquery --list | grep -Fxq "$BRIDGE"; then
    echo "$BRIDGE is already configured outside this script; refusing to modify it." >&2
    exit 1
fi

BACKUP_FILE="${INTERFACES_FILE}.bak.$(date +%Y%m%d%H%M%S)"
TEMP_FILE="$(mktemp "${INTERFACES_FILE}.XXXXXX")"
trap 'rm -f "$TEMP_FILE"' EXIT

cp -a "$INTERFACES_FILE" "$BACKUP_FILE"
cp -a "$INTERFACES_FILE" "$TEMP_FILE"

cat >> "$TEMP_FILE" <<EOF

$BEGIN_MARKER
auto $BRIDGE
iface $BRIDGE inet static
    address $BRIDGE_ADDRESS
    bridge-ports none
    bridge-stp off
    bridge-fd 0
    post-up echo 1 > /proc/sys/net/ipv4/ip_forward
    post-up iptables -t nat -A POSTROUTING -s '172.16.0.0/16' -o vmbr0 -j MASQUERADE
    post-down iptables -t nat -D POSTROUTING -s '172.16.0.0/16' -o vmbr0 -j MASQUERADE
$END_MARKER
EOF

mv "$TEMP_FILE" "$INTERFACES_FILE"

echo "Added $BRIDGE ($BRIDGE_ADDRESS) to $INTERFACES_FILE."
echo "Backup saved to $BACKUP_FILE."
echo "Applying network configuration..."

if ! ifreload -a; then
    echo "Network reload failed. Configuration remains in place; restore $BACKUP_FILE if needed." >&2
    exit 1
fi

echo "$BRIDGE is configured as an internal Proxmox bridge."