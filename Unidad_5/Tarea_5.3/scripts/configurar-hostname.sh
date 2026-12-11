#!/usr/bin/env bash
set -euo pipefail
if [[ $# -ne 1 || ! "$1" =~ ^[a-zA-Z0-9-]{1,63}$ ]]; then echo "Uso: sudo bash $0 srv-app|srv-data" >&2; exit 2; fi
hostnamectl set-hostname "$1"
hostnamectl

