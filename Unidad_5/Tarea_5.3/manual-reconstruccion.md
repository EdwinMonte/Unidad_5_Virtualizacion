# Manual de reconstrucción · Tarea 5.3

Guía para volver a crear el laboratorio desde dos VM Ubuntu en VMware Workstation Pro. Los comandos de salida que aparecen son formatos ilustrativos; IP y estados dependen del equipo.

## 1. Crear una red privada en VMware

1. En **Edit > Virtual Network Editor**, agregar VMnet2 como Host-only y asignar `172.28.60.0/24`.
2. Asignar `172.28.60.1/24` al adaptador del host y desactivar el DHCP de VMware en esa VMnet.
3. Crear dos VM Ubuntu: `srv-app` con 2 vCPU y 2 GB RAM y `srv-data` con 2 vCPU y 2 GB RAM. Conectar en ambas una NIC a VMnet2. Añadir NAT temporal a srv-app para paquetes.
4. Verificar que la LAN/VPN real no utiliza esa misma subred. No conectar el DHCP de laboratorio a VMnet0/bridge.

## 2. Direcciones persistentes con Netplan

Dentro de cada VM, identificar primero el nombre de la NIC host-only:

```bash
ip -br link
ip -br addr
```

En `srv-app`, crear `/etc/netplan/60-unidad5.yaml` con la NIC privada (ejemplo `ens37`):

```yaml
network:
  version: 2
  ethernets:
    ens37:
      dhcp4: false
      addresses: [172.28.60.10/24]
```

En `srv-data`, usar `172.28.60.20/24` y el nombre que muestre `ip -br link`:

```bash
sudo chmod 600 /etc/netplan/60-unidad5.yaml
sudo netplan generate
sudo netplan apply
ip -br addr
ip route
```

Resultado esperado: srv-app responde en `.10`, srv-data en `.20` y ambas tienen ruta conectada `172.28.60.0/24`. srv-data no debe mostrar una ruta `default` después de quitar la NIC NAT temporal.

## 3. Instalar el motor de contenedores

```bash
sudo apt-get update
sudo apt-get install -y docker.io docker-compose-v2
sudo systemctl enable --now docker
sudo docker version
sudo docker compose version
```

Comprueba las versiones y que el servicio `docker` esté activo. En una VM con menos de 2 GB libres, despliega solo los servicios necesarios y evita compilar imágenes.

## 4. Copiar repositorio y configurar secretos

```bash
git clone https://github.com/USUARIO/REPOSITORIO.git
cd REPOSITORIO/Unidad_5/Tarea_5.3
cp .env.example .env
chmod 600 .env
nano .env
```

Cambiar `POSTGRES_PASSWORD` por un valor aleatorio local. No pegar credenciales en terminal compartida, issues, README ni archivos versionados. Si el laboratorio no tiene Git, copia la carpeta por VMware Shared Folders y monta HGFS en `/mnt/hgfs`.

## 5. Desplegar y revisar

```bash
docker compose config
docker compose pull
docker compose up -d
docker compose ps
docker compose logs --tail=50
```

`config` valida las variables y estructura; `pull` descarga imágenes antes del arranque; `up -d` crea redes/volúmenes y arranca procesos. En el ejemplo, web, proxy y base de datos deben aparecer `Up`; PostgreSQL pasa a `healthy` después de inicializarse. Si el estado permanece `unhealthy` o `Restarting`, inspecciona `docker compose logs db` y revisa `.env`.

Comprobaciones de aplicación:

```bash
docker compose exec db pg_isready -U "$POSTGRES_USER" -d "$POSTGRES_DB"
docker compose exec db psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c 'SELECT now();'
curl -kI https://localhost
```

El certificado `tls internal` de Caddy es de una CA local, por eso `curl` necesita `-k` en este ejemplo. La muestra `HTTP/2 200` significa que el proxy contestó. PostgreSQL no publica un puerto al host; solo sus contenedores autorizados pueden conectarse.

## 6. DNS, DHCP y almacenamiento

Desde cliente conectado solo a VMnet2, consultar DNS:

```bash
dig @172.28.60.20 app.lab.test A +short
```

Se espera `172.28.60.10`. El servicio DHCP debe asignarse exclusivamente a la red privada. Antes de habilitarlo, confirmar que VMware DHCP está apagado en VMnet2 y que srv-data no tiene NIC bridge. Un cliente solicita dirección con `sudo dhclient -v INTERFAZ`; la concesión debe pertenecer al pool documentado.

En srv-data se puede ejecutar DNS y DHCP de laboratorio con `dnsmasq`. Instalar el paquete y crear una configuración limitada a la NIC privada identificada con `ip -br addr`:

```bash
sudo apt-get install -y dnsmasq
sudo tee /etc/dnsmasq.d/unidad5.conf >/dev/null <<'EOF'
interface=ens33
bind-interfaces
dhcp-range=172.28.60.100,172.28.60.150,255.255.255.0,8h
dhcp-option=option:dns-server,172.28.60.20
address=/app.lab.test/172.28.60.10
EOF
sudo systemctl restart dnsmasq
sudo systemctl status dnsmasq --no-pager
```

Reemplazar `ens33` por la NIC privada real. No agregar `dhcp-option=router` si el segmento no debe tener salida. En srv-data, confirmar `ip route` y que no exista gateway predeterminado.

Para NFSv4, limitar la exportación a `172.28.60.0/24`, instalar `nfs-kernel-server` y abrir TCP/2049 solo en el segmento privado. Desde un cliente:

```bash
sudo apt-get install -y nfs-common
showmount -e 172.28.60.20
sudo mkdir -p /mnt/compartido
sudo mount -t nfs4 172.28.60.20:/srv/nfs /mnt/compartido
```

La exportación esperada es `/srv/nfs`. Si el montaje falla, revisar IP, `systemctl status nfs-server` y firewall.

Preparar NFS en srv-data:

```bash
sudo apt-get install -y nfs-kernel-server
sudo mkdir -p /srv/nfs
sudo chown nobody:nogroup /srv/nfs
echo '/srv/nfs 172.28.60.0/24(rw,sync,no_subtree_check)' | sudo tee /etc/exports.d/unidad5.exports
sudo exportfs -rav
sudo systemctl enable --now nfs-server
```

PostgreSQL se despliega en srv-data con Compose o como paquete; ajustar `listen_addresses` a `172.28.60.20` y en `pg_hba.conf` autorizar `172.28.60.10/32` con SCRAM. El cortafuegos acepta TCP 5432 solo desde la VM de aplicación. Verificar:

```bash
ss -lntp | grep 5432
sudo -u postgres psql -c 'SHOW listen_addresses;'
```

La salida debe mostrar escucha en la IP privada; no usar `0.0.0.0` en la interfaz puente.

## 7. Snapshot y restauración

1. Anotar el estado inicial de los servicios y resolver HTTPS y DNS.
2. En Workstation, abrir **VM > Snapshot > Take Snapshot** y guardar `base-funcional-YYYYMMDD`.
3. Provocar una falla reversible: cambiar temporalmente `reverse_proxy web:80` por `reverse_proxy web:9999` en Caddyfile y ejecutar `docker compose restart proxy`.
4. Ejecutar `curl -kI https://localhost`. Se espera un error de gateway porque no hay proceso en el puerto 9999.
5. En Snapshot Manager, restaurar el snapshot base, arrancar la VM y comprobar `docker compose ps`, HTTPS, DNS, PostgreSQL y NFS.

La restauración devuelve la VM al estado guardado. Un rollback puede descartar transacciones posteriores; conserva también el dump lógico y una copia fuera de la VM. No interrumpas el host mientras Workstation consolida un snapshot.

Respaldo lógico:

```bash
mkdir -p backups
docker compose exec -T db pg_dump -U "$POSTGRES_USER" "$POSTGRES_DB" > "backups/db-$(date +%F-%H%M).sql"
sha256sum backups/*
```

Guarda la copia fuera del disco virtual y excluye datos reales del repositorio público.

## 8. Exportar o reconstruir

Con la VM apagada, usar **File > Export to OVF** si la edición de Workstation incluye la opción. Como alternativa, conservar Compose, scripts y manual como infraestructura como código. No versionar OVA/OVF junto a los archivos de configuración: suelen ser grandes.

