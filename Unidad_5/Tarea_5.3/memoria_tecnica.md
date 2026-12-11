# Tarea 5.3 · Proyecto integrador de virtualización de servicios

**Unidad 5: Virtualización**  
**Alumno:** Edwin Montemayor Medrano  
**Matrícula:** I23050348  
**Docente:** Miguel Ruben Riojas  
**Semestre:** 7.º  
**Fecha:** 11 de diciembre de 2026

## Índice

1. Propósito y alcance
2. Diseño de la infraestructura
3. Inventario y puertos
4. Despliegue de servicios
5. Respaldo, snapshots y restauración
6. Validación funcional
7. Reconstrucción y conclusiones
8. Referencias

## 1. Propósito y alcance

Esta memoria integra servicios esenciales de una red cliente-servidor: DNS, DHCP, web HTTPS, base de datos y almacenamiento compartido. DNS, DHCP, PostgreSQL y NFS se asignan a la VM de datos conectada a una red privada. El proxy HTTPS representa la entrada web. Compose demuestra el despliegue de aplicación y base de datos en Linux; la infraestructura de VMware sigue siendo necesaria para cumplir la práctica de virtualización.

El equipo tiene 8 GB de RAM y una VM Ubuntu Server 26.04.1, cuatro vCPU, 4 GB de memoria, NAT y una interfaz privada. Estos datos se obtuvieron leyendo la configuración de VMware. La VM contiene prácticas previas, por lo que el plan propone crear una copia o nueva `srv-app` y una `srv-data` separada. Los servicios del proyecto todavía se deben instalar.

## 2. Diseño de la infraestructura

```text
                         Internet / LAN del anfitrión
                                   |
                             VMware NAT (vmnet8)
                                   |
                     +-------------+------------+
                     | srv-app / 2 GB           |
                     | Caddy HTTPS :443         |
                     | web de ejemplo           |
                     +-------------+------------+
                                   | 172.28.60.0/24 (VMnet2 host-only)
                     +-------------+------------+
                     | srv-data / 2 GB          |
                     | DNS :53, DHCP :67        |
                     | PostgreSQL :5432, NFS    |
                     +--------------------------+
```

El direccionamiento de laboratorio es `srv-app=172.28.60.10/24`, `srv-data=172.28.60.20/24` y anfitrión `172.28.60.1/24`. La red host-only no se puentea a la LAN. DHCP usa un rango acotado entre `.100` y `.150` solo para clientes conectados a VMnet2; no se habilita DHCP en bridge ni en una red de campus/domicilio. Para aislar un cliente se puede añadir temporalmente una tercera VM con 768 MB de RAM, encenderla después de apagar Fedora y Windows Server, y conectar su NIC solo a VMnet2.

## 3. Inventario y puertos

| Servicio | Host lógico | Puerto/protocolo | Finalidad |
|---|---|---|---|
| DNS autoritativo/recursivo de laboratorio | srv-data | 53 TCP/UDP | Resolver `lab.test` en la red privada |
| DHCP | srv-data | 67 UDP servidor, 68 UDP cliente | Arrendar direcciones a clientes de VMnet2 |
| HTTPS | srv-app | 443 TCP | Publicar web detrás del reverse proxy |
| HTTP interno | srv-app | 8080 TCP | Aplicación de demostración |
| PostgreSQL | srv-data (diseño final); srv-app (Compose demostrativo) | 5432 TCP, red privada | Persistencia de la aplicación |
| NFSv4 | srv-data | 2049 TCP, solo VMnet2 | Volumen de archivos compartidos |

El puerto DHCP nunca se publica en la interfaz puente ni en la interfaz NAT. PostgreSQL y NFS tampoco deben exponerse en la LAN. Los dominios `.test` se usan para pruebas y no son nombres DNS públicos.

## 4. Despliegue de servicios

### 4.1 Preparar la red privada

En Virtual Network Editor crear VMnet2 como Host-only, con la red `172.28.60.0/24`, adaptador virtual del host `.1`, y DHCP de VMware desactivado. Si se utilizará el servicio DHCP propio de dnsmasq, no debe existir otro DHCP en el mismo segmento. La NIC privada de ambas VM debe usar exactamente VMnet2.

Dentro de cada Ubuntu, confirmar interfaces y rutas antes de asignar direcciones:

```bash
ip -br link
ip -br addr
ip route
```

En srv-app asignar `.10/24` a la interfaz host-only; en srv-data `.20/24`. La NIC NAT conserva el gateway solo en srv-app durante la instalación. srv-data funciona sin una ruta predeterminada durante las pruebas aisladas.

### 4.2 Instalar Docker Engine y Compose

Este paso instala paquetes y requiere acceso de red en la VM de aplicación:

```bash
sudo apt-get update
sudo apt-get install -y docker.io docker-compose-v2
sudo systemctl enable --now docker
sudo docker version
sudo docker compose version
```

Si `docker-compose-v2` no está en los repositorios habilitados para esa versión, usar el paquete oficial Docker Engine siguiendo la documentación de la distribución y confirmar `docker compose version` antes de continuar. En una instalación productiva se recomienda fijar versiones de imágenes en vez de usar `latest`.

### 4.3 Configurar variables y desplegar

`docker-compose.yml` contiene la aplicación web de demostración, Caddy y PostgreSQL. DNS, DHCP y NFS se configuran en srv-data con paquetes del sistema. Copiar `.env.example` a `.env`, reemplazar los valores de ejemplo y proteger el archivo (`chmod 600 .env`). Revisar primero el modelo:

```bash
cp .env.example .env
chmod 600 .env
nano .env
docker compose config
docker compose up -d
docker compose ps
```

`docker compose config` valida la sintaxis y expande variables; no prueba conectividad ni que las imágenes estén descargadas. `up -d` descarga las imágenes declaradas si es necesario y arranca los servicios en segundo plano. `ps` debe mostrar estado `Up` o `healthy` cuando el servicio incluya healthcheck. Un contenedor en estado `Restarting` requiere revisar `docker compose logs SERVICIO`. Este Compose concentra web, proxy y una base de datos de demostración en srv-app; para la topología final, PostgreSQL se instala en srv-data, se elimina `db` de srv-app y el cortafuegos de srv-data permite 5432 solo desde `172.28.60.10`.

Solo srv-app expone HTTPS. DNS, DHCP, PostgreSQL y NFS permanecen accesibles en la red host-only desde los equipos autorizados.

### 4.4 DNS y resolución del nombre de prueba

Configurar el servicio DNS para mapear `app.lab.test` a `172.28.60.10` en el segmento privado. Desde un cliente en VMnet2:

```bash
dig @172.28.60.20 app.lab.test A
getent hosts app.lab.test
```

La respuesta DNS debe contener `172.28.60.10` en el registro A. Si `dig` muestra `connection timed out`, revisar que el servicio DNS esté activo, que UDP y TCP 53 sean accesibles y que el cliente consulte al DNS `172.28.60.20`. El dominio de prueba no se resolverá en DNS público.

### 4.5 DHCP dentro de una red aislada

Al conectar una VM cliente temporalmente solo a VMnet2, solicitar DHCP:

```bash
sudo dhclient -r INTERFAZ
sudo dhclient -v INTERFAZ
ip -br addr show INTERFAZ
```

La dirección esperada está dentro de `172.28.60.100–172.28.60.150`, con máscara `/24`, DNS `172.28.60.20` y gateway de laboratorio solo si así se define en el pool. El rango se limita a la red host-only para evitar responder en la LAN real. Si el cliente recibe una IP fuera del rango, revisar el DHCP de VMware: debe estar desactivado en VMnet2.

### 4.6 HTTPS, base de datos y almacenamiento

El proxy Caddy termina TLS y reenvía a la aplicación web dentro de la red Docker. Para el dominio `.test`, Caddy puede emitir un certificado local no confiable automáticamente; el navegador avisará que la CA local no es pública. Esto cifra la comunicación del laboratorio, pero no equivale a un certificado de una autoridad pública. Instalar la CA de laboratorio en un cliente de prueba únicamente si se desea comprobar la cadena sin advertencias.

Comprobar HTTPS local y conexión a PostgreSQL:

```bash
curl -kI https://app.lab.test
docker compose exec db pg_isready -U "$POSTGRES_USER"
docker compose exec db psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c 'SELECT now();'
```

El `-k` evita validar la CA local de Caddy en esta prueba. La respuesta HTTP debe ser `200` o la página de bienvenida configurada. En despliegue de una sola VM, `pg_isready` debe reportar que acepta conexiones y `SELECT` devuelve la hora del motor. En despliegue segmentado, ejecutar desde srv-app `pg_isready -h 172.28.60.20 -U appuser -d aplicacion`. Si hay error de autenticación, revisar la clave de la primera inicialización; cambiar variables no modifica automáticamente usuarios existentes en un volumen persistente.

Probar NFSv4 desde una VM cliente de VMnet2:

```bash
sudo apt-get install -y nfs-common
showmount -e 172.28.60.20
sudo mkdir -p /mnt/compartido
sudo mount -t nfs4 172.28.60.20:/srv/nfs /mnt/compartido
touch /mnt/compartido/prueba.txt
ls -l /mnt/compartido
```

La exportación debe limitarse a `172.28.60.0/24`. `showmount` enumera exportaciones; la escritura puede requerir ajustar UID/GID y permisos de la carpeta del servidor. NFS solo es visible en el segmento privado.

## 5. Respaldo, snapshots y restauración

Snapshot de VM registra el estado del disco virtual en un instante; si incluye memoria, requiere espacio adicional. Antes de cambiar reglas DNS o configuración de proxy:

1. Detener la carga de escritura o detener los servicios de forma ordenada.
2. En Workstation, abrir **VM > Snapshot > Take Snapshot**, asignar un nombre con fecha y descripción y documentar qué VM se tomó.
3. Ejecutar el cambio controlado (por ejemplo, sustituir el destino del proxy por el puerto `9999`).
4. Verificar que `curl -kI https://app.lab.test` falla y capturar el diagnóstico de terminal en la bitácora personal.
5. Elegir el snapshot nombrado en **Snapshot Manager > Go To**, esperar a que se complete la reversión y arrancar la VM.
6. Validar `docker compose ps`, `curl -kI`, `pg_isready`, DNS y montaje NFS.

La restauración de snapshot vuelve la VM completa al estado anterior. Si el volumen de base de datos estaba activo, usar una copia lógica además del snapshot: un rollback puede descartar transacciones posteriores. El snapshot no reemplaza el respaldo fuera de la VM.

Respaldo lógico PostgreSQL y archivos:

```bash
mkdir -p backups
docker compose exec -T db pg_dump -U "$POSTGRES_USER" "$POSTGRES_DB" > "backups/db-$(date +%F-%H%M).sql"
tar -czf "backups/nfs-$(date +%F-%H%M).tar.gz" -C /srv/nfs .
sha256sum backups/*
```

Guardar los respaldos fuera del disco de la VM y no subir datos reales al repositorio público. Para restaurar una base de laboratorio vacía:

```bash
cat backups/db-FECHA-HORA.sql | docker compose exec -T db psql -U "$POSTGRES_USER" "$POSTGRES_DB"
```

## 6. Validación funcional

Los siguientes comandos describen criterios de aceptación reproducibles. Las salidas son muestras ilustrativas, no transcripciones de pruebas ejecutadas en esta sesión.

```bash
docker compose ps
```

Muestra de estado saludable:

```text
NAME       SERVICE   STATUS
u5-web     web       Up
u5-proxy   proxy     Up
u5-db      db        Up (healthy)
u5-dns     dns       Up
u5-nfs     nfs       Up
```

```bash
dig @172.28.60.20 app.lab.test A +short
curl -kI https://app.lab.test
docker compose exec db pg_isready
showmount -e 172.28.60.20
```

La secuencia comprueba resolución, negociación HTTP sobre TLS, disponibilidad de PostgreSQL y exportaciones NFS. DHCP se prueba desde un cliente unido solo a VMnet2. Anotar versiones, IP, resultado y causa de errores en una bitácora técnica local; no se debe describir un resultado esperado como si se hubiera observado.

## 7. Reconstrucción y conclusiones

La reconstrucción parte de una VM Ubuntu nueva con red host-only, instala dependencias, copia el repositorio, crea `.env`, valida Compose, levanta los servicios, toma snapshot base y ejecuta las comprobaciones. `manual-reconstruccion.md` presenta la secuencia completa y los comandos separados por VM.

La arquitectura integra servicios que tienen distintas necesidades de red. HTTPS es la puerta de entrada, DNS permite usar nombres internos, DHCP asigna direcciones solo al segmento aislado, PostgreSQL conserva los datos de la aplicación y NFS comparte archivos. La separación de srv-app y srv-data reduce exposición. Con 8 GB de RAM se prioriza un laboratorio de dos VM y pruebas controladas; una instalación de alta disponibilidad o una medición de rendimiento de producción requiere más memoria, respaldo y supervisión.

## 8. Referencias

Consultar `fuentes.md` para enlaces a VMware, Docker, Ubuntu, PostgreSQL, Caddy, dnsmasq y NFS.

