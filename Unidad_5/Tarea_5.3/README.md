# Unidad 5 · Tarea 5.3 · Proyecto integrador

Repositorio de referencia para integrar DNS, DHCP, HTTPS, PostgreSQL y almacenamiento en una arquitectura Ubuntu Server sobre VMware Workstation Pro.

## Archivos

- `memoria_tecnica.md`: diseño, inventario, comandos de despliegue, pruebas, snapshots y conclusiones.
- `manual-reconstruccion.md`: reconstrucción paso a paso desde VM Ubuntu limpias.
- `docker-compose.yml`, `Caddyfile`, `web/`: aplicación HTTPS y base de datos de demostración en srv-app.
- `inventario_servicios.csv`: nombres, direcciones, puertos y propósito.
- `scripts/`: hostname y respaldo lógico.
- `.env.example`: variables de ejemplo. Copiar como `.env` y cambiar la clave local; nunca versionar `.env`.

## Infraestructura recomendada

Dos VM en una red VMware host-only `172.28.60.0/24`: srv-app `172.28.60.10` y srv-data `172.28.60.20`. DHCP de VMware apagado en ese segmento; el DHCP de laboratorio solo atiende clientes de esa red privada. NAT temporal sirve para obtener paquetes y se retira del servidor de datos al terminar.

Con 8 GB de RAM física, asignar 2 GB a cada VM y trabajar solamente con ese par de máquinas en el laboratorio integrador. No activar DHCP en una interfaz bridge conectada a la LAN.

## Despliegue de la aplicación de demostración

La topología estrictamente segmentada mantiene DNS, DHCP, PostgreSQL y NFS en srv-data. Compose incluido despliega web, proxy HTTPS y una base de datos de demostración en srv-app para comprobar el stack web. Usa una contraseña única en `.env`:

```bash
cp .env.example .env
chmod 600 .env
nano .env
docker compose config
docker compose up -d
docker compose ps
curl -kI https://localhost
```

`.env` queda excluido de Git. Caddy crea una CA local para HTTPS; `curl -k` se usa solo para probar en este laboratorio. El archivo Compose no publica el puerto de PostgreSQL.

DNS, DHCP y NFS de srv-data se configuran según `manual-reconstruccion.md`. Para conservar la segmentación, instala PostgreSQL en srv-data y quita el servicio `db` del Compose de demostración antes de conectar la web. Las pruebas desde un cliente conectado únicamente a VMnet2 se explican en `memoria_tecnica.md`.

## Respaldo y recuperación

Usar snapshots de Workstation como punto de reversión antes de cambios de laboratorio y `scripts/backup.sh` para exportar respaldo lógico de PostgreSQL. Copiar los backups fuera del disco virtual. Un snapshot no sustituye un respaldo separado.

## Versionado público

```powershell
git add Unidad_5/Tarea_5.3
git commit -m "Agregar proyecto integrador de virtualización"
git push
```

El `.gitignore` excluye OVA, OVF, discos virtuales, secretos y copias de datos.

