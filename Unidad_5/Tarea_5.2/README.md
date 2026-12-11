# Unidad 5 · Tarea 5.2 · VMware Workstation Pro en Windows

Laboratorio de **dos entornos** con **cuatro VM servidor** (dos por entorno). Con 8 GB de RAM, ejecuta **un entorno a la vez**: 2.5 GB asignados a sus VM, más el consumo de VMware y Windows. No enciendas las cuatro simultáneamente.

## Entregables

- `Tarea_5.2_Reporte_tecnico.pdf`: memoria con topología, comandos y criterios de validación.
- `crear-laboratorios.ps1`: crea cuatro configuraciones `.vmx` y discos VMDK de crecimiento dinámico. Requiere una ISO de Ubuntu Server y `vmware-vdiskmanager.exe`.
- `gestionar-entorno.ps1`: inicia o apaga cada par de VM con `vmrun.exe`, evitando arrancar ambos entornos simultáneamente.
- `scripts-guest/`: configura las IP privadas y levanta un servicio HTTP de prueba dentro de Ubuntu.
- `capturar-evidencia.ps1`: registra pruebas desde el anfitrión Windows.

## Topología

```text
Entorno A - servicio en LAN física
LAN física -- VMnet0/bridge -- A-web (DHCP) -- VMnet2/host-only -- A-backend 172.28.52.20
                                         172.28.52.10                 (sin gateway)
Anfitrión Windows ----------------------- VMnet2 172.28.52.1

Entorno B - servicio bajo NAT
Red externa -- VMnet8/NAT -- B-web (DHCP) -- VMnet3/host-only -- B-backend 172.28.53.20
                                     172.28.53.10                 (sin gateway)
Anfitrión Windows ------------------- VMnet3 172.28.53.1
```

Host-only permite comunicación **con el anfitrión**. El backend no tiene salida por defecto porque no se le asigna gateway ni otro adaptador. Los dos entornos usan subredes privadas distintas. El anfitrión no debe tener habilitado el reenvío IP entre ellas.

## Requisitos previos

1. VMware Workstation Pro en Windows, virtualización de CPU activada y al menos 35 GB libres para imágenes, snapshots y sistemas instalados. Los VMDK se crean como *growable*, pero pueden crecer hasta el tamaño lógico configurado.
2. ISO de Ubuntu Server 24.04 LTS descargada por ti. Verifica su SHA256 con la fuente oficial antes de instalar.
3. En **Edit > Virtual Network Editor > Change Settings**, configura VMnet0 como *Bridged* al adaptador físico correcto, VMnet8 como *NAT* y crea VMnet2 y VMnet3 como *Host-only*. Usa 172.28.52.0/24 y 172.28.53.0/24 respectivamente; activa el adaptador virtual del anfitrión con `.1` en cada red y desactiva el DHCP de VMware en VMnet2/3. Confirma que estas subredes no se solapan con tu LAN/VPN. Evita conectar el modo puente a una red empresarial sin permiso.
4. Abre PowerShell en esta carpeta. No es necesario cambiar la política global de ejecución.

## Crear y configurar

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\crear-laboratorios.ps1 -IsoPath 'C:\ruta\ubuntu-24.04-live-server-amd64.iso'
```

El script escribe las VM en `maquinas/` (excluida de Git). Abre cada `.vmx` en Workstation e instala Ubuntu Server desde la ISO. Instala primero **A-web y A-backend**; apágalas antes de usar **B-web y B-backend**. El script no enciende VM ni modifica el Editor de red virtual.

Después de instalar Ubuntu, puedes gestionar cada par sin encender las cuatro VM:

```powershell
.\gestionar-entorno.ps1 -Entorno A -Accion iniciar
.\gestionar-entorno.ps1 -Entorno A -Accion apagar
.\gestionar-entorno.ps1 -Entorno B -Accion iniciar
```

En cada Ubuntu, identifica interfaces con `ip -br link` e `ip -br addr`. En la VM frontal, la NIC con DHCP es la primera y la privada la segunda. En el backend, la única NIC es la privada. Copia `scripts-guest/` mediante USB virtual o carpeta compartida y ejecuta desde la **consola de la VM**. Si el backend no incluye `open-vm-tools`, puedes conectar **temporalmente** una NIC NAT para instalarlo y copiar archivos; retírala antes de las pruebas de aislamiento y verifica que desapareció su ruta predeterminada.

```bash
# Sustituye ens37/ens33 por los nombres reales que muestre ip -br link.
sudo bash scripts-guest/configurar-red-privada.sh ens37 172.28.52.10/24   # A-web
sudo bash scripts-guest/configurar-red-privada.sh ens33 172.28.52.20/24   # A-backend
sudo bash scripts-guest/configurar-red-privada.sh ens37 172.28.53.10/24   # B-web
sudo bash scripts-guest/configurar-red-privada.sh ens33 172.28.53.20/24   # B-backend
sudo bash scripts-guest/servicio-demo.sh A-web 172.28.52.10                # En A-web
sudo bash scripts-guest/servicio-demo.sh A-backend 172.28.52.20            # En A-backend
```

Las últimas dos órdenes tienen equivalentes `B-web 172.28.53.10` y `B-backend 172.28.53.20` en el entorno B. El servidor de prueba escucha en TCP 8080. Si `ufw` está activo, permite TCP 8080 solo desde la subred privada correspondiente.

## Carpeta compartida anfitrión-huésped

En Workstation: **VM > Settings > Options > Shared Folders > Always enabled > Add**. Comparte una carpeta local `evidencias/` como `evidencias` en modo **Read-only** para suministrar scripts. En Ubuntu instala `open-vm-tools` mientras la VM tenga acceso a paquetes. Si la carpeta no aparece automáticamente:

```bash
vmware-hgfsclient
sudo mkdir -p /mnt/hgfs
sudo vmhgfs-fuse .host:/ /mnt/hgfs -o allow_other
ls /mnt/hgfs/evidencias
```

La carpeta compartida sirve para archivos; **no** es almacenamiento compartido de clúster. Si falla el montaje tras reiniciar, desactiva y reactiva Shared Folders en Workstation y registra la incidencia.

## Recursos físicos

| VM | vCPU | RAM | Disco lógico | NIC |
|---|---:|---:|---:|---|
| A-web, B-web | 2 | 1536 MB | 20 GB, VMDK growable | bridge o NAT + host-only |
| A-backend, B-backend | 1 | 1024 MB | 16 GB, VMDK growable | host-only |

El script acepta `-WebCpu`, `-BackendCpu`, `-WebMemoryMB` y `-BackendMemoryMB`. En Workstation, cambia vCPU y RAM **con las VM apagadas** para reasignar recursos entre entornos. Esto demuestra asignación ajustable, pero no equivale a hot-add ni a memoria dinámica de Hyper-V. Si tu docente exige ajuste en caliente, debes documentar la limitación y realizar esa parte en un hipervisor compatible.

## Validación de conectividad

Las salidas de ejemplo del PDF ilustran la forma de interpretar los comandos; se generaron como ejemplos y no como transcripción de una ejecución en este equipo. `capturar-evidencia.ps1` crea un registro de diagnóstico local cuando se ejecute con las VM activas. Criterios de aceptación del diseño:

1. Anfitrión → backend por VMnet2/3: ping y HTTP 8080 exitosos, salvo que el firewall del invitado bloquee ICMP.
2. Frontend → backend privado: ping y HTTP 8080 exitosos.
3. Backend → Internet o LAN física: sin ruta predeterminada, debe fallar.
4. A-web → LAN física: obtiene IP por DHCP y responde desde otro equipo autorizado de esa LAN.
5. B-web → Internet: salida mediante NAT; desde la LAN física no se inicia conexión directa sin port forwarding.
6. A-backend ↔ B-backend: no se prueban encendidos juntos en un host de 8 GB. La separación se sustenta en VMnet2/3 y ausencia de reenvío IP; si se requiere prueba directa, ejecuta solo los dos backend (2 GB RAM) y documenta la ruta y el resultado.

## Organización y publicación en GitHub

Conserva esta carpeta en `Unidad_5/Tarea_5.2/`. El PDF, los archivos Markdown y los scripts son los entregables versionados. `.gitignore` excluye discos virtuales, ISO y registros locales.

```powershell
# Desde la raíz del repositorio local que contiene Unidad_5
git init
git add Unidad_5/Tarea_5.2
git commit -m "Documentar laboratorio VMware de la Tarea 5.2"
git branch -M main
# Sustituye USUARIO y REPOSITORIO por los de tu cuenta
git remote add origin https://github.com/USUARIO/REPOSITORIO.git
git push -u origin main
```

Si el repositorio ya existe, omite `git init` y `git remote add`. Crea primero el repositorio público vacío en GitHub y usa su URL exacta. Estos comandos publican la documentación cuando se ejecutan con tu cuenta autenticada.

## Solución de problemas

| Síntoma | Comprobación | Corrección |
|---|---|---|
| Bridge sin dirección IP | Adaptador físico de VMnet0 y DHCP de la LAN | Seleccionar el adaptador activo; comprobar que la LAN acepta otra MAC |
| Backend sin respuesta | VMnet2/3, IP y máscara, estado de la NIC | Conectar ambos huéspedes a la misma VMnet del entorno |
| Ping funciona, HTTP falla | `ss -lntp` y `systemctl status unidad5-http` | Revisar IP de escucha y TCP 8080 en el firewall |
| Backend tiene Internet | `ip route` y NIC adicionales | Retirar la NIC NAT temporal y la ruta predeterminada |
| Carpeta HGFS ausente | `vmware-hgfsclient` | Activar Shared Folders y montar con vmhgfs-fuse |
| Windows se ralentiza | Administrador de tareas y VM encendidas | Apagar el otro entorno y cerrar aplicaciones con alto consumo |

## Servicio accesible por la LAN

El servicio predeterminado escucha en la IP privada para validar el backend. Para demostrar HTTP por la interfaz puente de A-web, cambia su escucha a todas las interfaces y abre solo el puerto de prueba en el firewall:

```bash
# Solo en A-web
sudo sed -i 's/--bind 172.28.52.10/--bind 0.0.0.0/' /etc/systemd/system/unidad5-http.service
sudo systemctl daemon-reload
sudo systemctl restart unidad5-http.service
ip -br addr
ss -lntp | grep 8080
```

Desde otro equipo autorizado de la LAN usa `curl http://IP_LAN_DE_A_WEB:8080/`, sustituyendo la dirección por la que muestra la interfaz puente. En B-web el servicio privado sigue accesible por VMnet3; una publicación a través de NAT requeriría una regla adicional de reenvío de puertos.

