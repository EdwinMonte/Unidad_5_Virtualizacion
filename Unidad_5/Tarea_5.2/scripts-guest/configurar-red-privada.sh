#!/usr/bin/env bash
set -euo pipefail
if [[ $# -ne 2 ]]; then echo "Uso: sudo bash $0 INTERFAZ IP/PREFIJO"; exit 2; fi
iface="$1"; address="$2"
if [[ ! "$iface" =~ ^[a-zA-Z0-9_.-]+$ ]] || [[ ! "$address" =~ ^[0-9.]+/[0-9]+$ ]]; then
  echo 'Interfaz o dirección inválida.'; exit 2
fi
ip link show "$iface" >/dev/null
file="/etc/netplan/60-unidad5-${iface}.yaml"
cat > "$file" <<YAML
network:
  version: 2
  ethernets:
    $iface:
      dhcp4: false
      addresses: [$address]
      optional: true
YAML
chmod 600 "$file"
netplan generate
netplan apply
ip -br address show "$iface"
ip route

