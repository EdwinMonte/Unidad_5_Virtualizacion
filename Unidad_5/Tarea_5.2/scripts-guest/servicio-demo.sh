#!/usr/bin/env bash
set -euo pipefail
if [[ $# -ne 2 ]]; then echo "Uso: sudo bash $0 NOMBRE IP_PRIVADA"; exit 2; fi
name="$1"; address="$2"
if [[ ! "$name" =~ ^[a-zA-Z0-9-]+$ ]] || [[ ! "$address" =~ ^[0-9.]+$ ]]; then exit 2; fi
command -v python3 >/dev/null || { echo 'Se requiere python3.'; exit 1; }
mkdir -p /opt/unidad5
printf 'Servidor: %s\nIP privada: %s\n' "$name" "$address" > /opt/unidad5/index.html
chmod -R a+rX /opt/unidad5
cat > /etc/systemd/system/unidad5-http.service <<EOF
[Unit]
Description=Servicio HTTP de prueba Unidad 5
After=network-online.target
Wants=network-online.target
[Service]
User=nobody
WorkingDirectory=/opt/unidad5
ExecStart=/usr/bin/python3 -m http.server 8080 --bind $address
Restart=on-failure
[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload
systemctl enable --now unidad5-http.service
systemctl --no-pager status unidad5-http.service

