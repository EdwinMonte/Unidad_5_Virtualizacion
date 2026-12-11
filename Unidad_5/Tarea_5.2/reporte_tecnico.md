# Tarea 5.2 · Despliegue de entornos y redes virtuales

**Unidad 5: Virtualización**  
**Alumno:** Edwin Montemayor Medrano  
**Matrícula:** I23050348  
**Docente:** Miguel Ruben Riojas  
**Semestre:** 7.º  
**Fecha:** 11 de diciembre de 2026

## Índice

1. Objetivo y alcance
2. Arquitectura de red
3. Configuración de máquinas y recursos
4. Procedimiento de implementación
5. Validación e interpretación de conectividad
6. Análisis y conclusiones
7. Referencias

## 1. Objetivo y alcance

Se diseñaron dos entornos de laboratorio en **VMware Workstation Pro sobre Windows**, cada uno con un servidor frontal y uno backend Ubuntu Server. El entorno A usa bridge hacia la LAN física y una red privada host-only. El entorno B usa NAT y otra red host-only. Con 8 GB de RAM física, se ejecuta solo un entorno de dos VM a la vez. Esta memoria presenta una especificación reproducible de configuración, automatización y diagnóstico para ambos entornos.

## 2. Arquitectura de red

```text
ENTORNO A: LAN física ⇄ VMnet0 (bridge) ⇄ A-web ⇄ VMnet2 (host-only) ⇄ A-backend
                                           DHCP LAN   172.28.52.10         172.28.52.20
                            Anfitrión Windows ⇄ VMnet2 172.28.52.1

ENTORNO B: Red externa ⇄ VMnet8 (NAT) ⇄ B-web ⇄ VMnet3 (host-only) ⇄ B-backend
                                         DHCP NAT  172.28.53.10         172.28.53.20
                            Anfitrión Windows ⇄ VMnet3 172.28.53.1
```

El host-only no significa aislamiento del anfitrión: Windows tiene un adaptador en VMnet2 y VMnet3. El backend se aísla de la LAN/Internet porque solo tiene una NIC privada y **no posee ruta predeterminada**. Las subredes privadas no deben coincidir con la LAN ni la VPN. VMnet0, VMnet8 y las redes personalizadas se configuran en Virtual Network Editor.

| Entorno | Segmento | Red / IP | Función | Acceso esperado |
|---|---|---|---|---|
| A | VMnet0 bridge | DHCP de la LAN | A-web visible en LAN autorizada | LAN ↔ A-web |
| A | VMnet2 host-only | 172.28.52.0/24 | Backend privado y host | host ↔ VM, web ↔ backend |
| B | VMnet8 NAT | DHCP de VMware | Salida de B-web | B-web → red externa |
| B | VMnet3 host-only | 172.28.53.0/24 | Backend privado y host | host ↔ VM, web ↔ backend |

## 3. Configuración de máquinas y recursos

| VM | Función | vCPU | RAM | Disco lógico | Adaptadores |
|---|---|---:|---:|---|---|
| A-web | Servidor frontal | 2 | 1536 MB | 20 GB growable | bridge + VMnet2 |
| A-backend | Servicio privado | 1 | 1024 MB | 16 GB growable | VMnet2 |
| B-web | Servidor frontal | 2 | 1536 MB | 20 GB growable | NAT + VMnet3 |
| B-backend | Servicio privado | 1 | 1024 MB | 16 GB growable | VMnet3 |

Cada par activo suma 2.5 GB de RAM asignada, además de Windows y la sobrecarga de VMware. Los discos VMDK tipo 0 son *monolithic sparse*: crecen al escribir, hasta el tamaño lógico indicado. La carpeta `evidencias/` puede compartirse entre anfitrión y huésped mediante VMware Tools/open-vm-tools en modo solo lectura.

Los valores de vCPU y RAM se configuran como parámetros del script. Workstation permite cambiarlos con la VM apagada para reasignar capacidad entre laboratorios; esta práctica **no demuestra hot-add de vCPU ni memoria dinámica en caliente**. Si se exige ese comportamiento en vivo, hace falta otro hipervisor y una VM invitada compatibles.

## 4. Procedimiento de implementación

### 4.1 Preparación

1. VMware Workstation Pro en Windows, virtualización de CPU activada y al menos 35 GB libres para imágenes, snapshots y sistemas instalados. Los VMDK se crean como *growable*, pero pueden crecer hasta el tamaño lógico configurado.
2. ISO de Ubuntu Server. La VM instalada en el equipo de práctica usa Ubuntu Server 26.04.1; si se utiliza la ISO que ya está en ese equipo, se conserva esa versión. Verifica el SHA256 publicado por Ubuntu antes de instalar cualquier sistema.
3. En **Edit > Virtual Network Editor > Change Settings**, configura VMnet0 como *Bridged* al adaptador físico correcto, VMnet8 como *NAT* y crea VMnet2 y VMnet3 como *Host-only*. Usa 172.28.52.0/24 y 172.28.53.0/24 respectivamente; activa el adaptador virtual del anfitrión con `.1` en cada red y desactiva el DHCP de VMware en VMnet2/3. Confirma que estas subredes no se solapan con tu LAN/VPN. Evita conectar el modo puente a una red empresarial sin permiso.
4. Abre PowerShell en esta carpeta. No es necesario cambiar la política global de ejecución.

### 4.2 Creación e instalación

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

### 4.3 Compartición de archivos

En Workstation: **VM > Settings > Options > Shared Folders > Always enabled > Add**. Comparte una carpeta local `evidencias/` como `evidencias` en modo **Read-only** para suministrar scripts. En Ubuntu instala `open-vm-tools` mientras la VM tenga acceso a paquetes. Si la carpeta no aparece automáticamente:

```bash
vmware-hgfsclient
sudo mkdir -p /mnt/hgfs
sudo vmhgfs-fuse .host:/ /mnt/hgfs -o allow_other
ls /mnt/hgfs/evidencias
```

La carpeta compartida sirve para archivos; **no** es almacenamiento compartido de clúster. Si falla el montaje tras reiniciar, desactiva y reactiva Shared Folders en Workstation y registra la incidencia.

### 4.4 Administración de recursos

| VM | vCPU | RAM | Disco lógico | NIC |
|---|---:|---:|---:|---|
| A-web, B-web | 2 | 1536 MB | 20 GB, VMDK growable | bridge o NAT + host-only |
| A-backend, B-backend | 1 | 1024 MB | 16 GB, VMDK growable | host-only |

El script acepta `-WebCpu`, `-BackendCpu`, `-WebMemoryMB` y `-BackendMemoryMB`. En Workstation, cambia vCPU y RAM **con las VM apagadas** para reasignar recursos entre entornos. Esto demuestra asignación ajustable, pero no equivale a hot-add ni a memoria dinámica de Hyper-V. Si tu docente exige ajuste en caliente, debes documentar la limitación y realizar esa parte en un hipervisor compatible.


### 4.5 Acceso HTTP mediante puente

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

## 5. Validación e interpretación de conectividad

Los siguientes criterios permiten comprobar la configuración. Cada comprobación relaciona origen, destino, comando y comportamiento previsto por el diseño.

| ID | Origen → destino | Comando de comprobación | Resultado esperado |
|---|---|---|---|
| P1 | Windows → A-backend | `ping 172.28.52.20`; `Test-NetConnection 172.28.52.20 -Port 8080` | Acceso por VMnet2 |
| P2 | A-web → A-backend | `ping -c 4 172.28.52.20`; `curl http://172.28.52.20:8080/` | Ping y HTTP exitosos |
| P3 | A-backend → Internet | `ip route`; `ping -c 4 1.1.1.1` | Sin gateway; falla salida |
| P4 | LAN física → A-web | IP de DHCP; ping/curl desde equipo autorizado | A-web accesible en LAN |
| P5 | Windows → B-backend | `ping 172.28.53.20`; `Test-NetConnection 172.28.53.20 -Port 8080` | Acceso por VMnet3 |
| P6 | B-web → B-backend | `ping -c 4 172.28.53.20`; `curl http://172.28.53.20:8080/` | Ping y HTTP exitosos |
| P7 | B-web → Internet | `ip route`; `traceroute -n 1.1.1.1` | Sale por VMnet8/NAT |
| P8 | B-backend → Internet | `ip route`; `ping -c 4 1.1.1.1` | Sin gateway; falla salida |
| P9 | Windows → carpeta compartida → Ubuntu | Crear archivo en host; leerlo en `/mnt/hgfs` | Lectura desde huésped |
| P10 | A-backend ↔ B-backend | Rutas y VMnet separados; prueba con solo los dos backend si se requiere | Sin ruta entre subredes |

Si el ping falla pero TCP 8080 funciona, revisar el bloqueo de ICMP en el firewall antes de atribuir el fallo a la red virtual. El `traceroute` puede requerir instalación previa en el servidor frontal. En B, la entrada desde la LAN física a B-web requiere port forwarding; NAT por sí solo no la publica.

### 5.1 Identificar la interfaz y su dirección

Antes de probar la comunicación, se revisa qué interfaz corresponde a cada adaptador de VMware. El nombre que muestra Linux puede cambiar entre instalaciones; por eso no conviene copiar `ens33` o `ens37` sin comprobarlo.

```bash
ip -br addr
ip route
```

En A-backend, una salida ilustrativa de la configuración definida en este documento es:

```console
ens33  UP  172.28.52.20/24
172.28.52.0/24 dev ens33 proto kernel scope link src 172.28.52.20
```

Estos extractos son ejemplos de lectura, no registros de una ejecución. Se omiten interfaces auxiliares y valores que dependen del equipo. La dirección pertenece a la red de VMnet2 y la máscara /24 identifica el segmento local. La ausencia de una línea que empiece por `default` indica que el backend no tiene una ruta general para destinos externos. Esto explica por qué puede comunicarse con 172.28.52.10 pero no salir a Internet.

### 5.2 Probar la comunicación dentro del segmento

Desde A-web se consulta primero el backend por IP, evitando que una configuración de DNS altere el diagnóstico:

```bash
ping -c 4 172.28.52.20
curl --connect-timeout 5 http://172.28.52.20:8080/
```

El ping envía cuatro solicitudes ICMP. Para una comunicación correcta se busca que las cuatro obtengan respuesta; la latencia varía según la carga del anfitrión. No se asigna aquí un tiempo de respuesta fijo. La petición HTTP comprueba una capa adicional: además de existir comunicación IP, debe haber un proceso escuchando en el puerto 8080.

Con el contenido que crea `servicio-demo.sh`, el cuerpo de la respuesta HTTP debe ser:

```console
Servidor: A-backend
IP privada: 172.28.52.20
```

Si `curl` devuelve `Connection refused`, se comprueba el servicio y el puerto. Si termina por tiempo agotado, se revisan también la VMnet, el estado de la NIC y el firewall. El resultado de una aplicación ofrece más información que un ping por sí solo.

### 5.3 Comprobar el servicio en Ubuntu

```bash
sudo systemctl status unidad5-http.service --no-pager
sudo journalctl -u unidad5-http.service -n 20 --no-pager
ss -lntp | grep 8080
```

El estado de systemd debe indicar `active (running)`. La consulta de sockets debe mostrar `LISTEN` en la dirección privada y el puerto 8080. En A-web, después del cambio para acceso desde la LAN, aparece `0.0.0.0:8080`: el proceso acepta conexiones IPv4 por cualquiera de las interfaces del servidor. El comando `journalctl` permite encontrar errores de dirección no disponible o de puerto ocupado sin reinstalar la VM.

### 5.4 Verificar el aislamiento del backend

```bash
ip route get 1.1.1.1
ping -c 4 1.1.1.1
```

En un backend con una sola NIC host-only y sin gateway, la búsqueda de ruta externa debe fallar. Una respuesta habitual de la primera orden es `RTNETLINK answers: Network is unreachable`. El texto puede variar según la herramienta y versión. Este comportamiento se analiza junto con la tabla de rutas; no basta con observar que un destino remoto no responde.

Si aparece una ruta predeterminada, se revisa si sigue conectada la NIC NAT utilizada durante la instalación de paquetes. Se retira ese adaptador y se comprueba nuevamente la ruta antes de considerar aislado el backend. En el frontal sí se conserva la salida externa: mediante la LAN en A y mediante NAT en B.

### 5.5 Verificar desde Windows

```powershell
Test-NetConnection 172.28.52.20 -Port 8080
Invoke-WebRequest -Uri 'http://172.28.52.20:8080/' -UseBasicParsing
tracert -d -h 5 -w 500 172.28.52.20
```

En la primera orden, `TcpTestSucceeded : True` es el indicador que confirma la apertura de una conexión TCP al servicio. La solicitud web debe devolver HTTP 200 si el servidor de prueba atiende correctamente. La traza ayuda a identificar el recorrido, aunque un asterisco puede deberse a filtrado de ICMP. Para el entorno B se repiten las órdenes con 172.28.53.20.

### 5.6 Revisar CPU, memoria y disco

```bash
nproc
free -h
lsblk -o NAME,SIZE,TYPE,MOUNTPOINTS
df -h /
```

`nproc` permite comprobar las CPU disponibles para el proceso. `free -h` distingue memoria usada, libre y disponible; la RAM que muestra Linux puede ser ligeramente inferior a la asignada por las reservas del sistema. `lsblk` presenta la capacidad del disco virtual, mientras que `df` muestra el espacio del sistema de archivos. Si se utiliza LVM, el tamaño de la raíz puede ser menor que el disco completo.

En Windows se puede consultar el tamaño de los archivos VMDK:

```powershell
Get-ChildItem '.\maquinas' -Recurse -Filter '*.vmdk' |
  Select-Object Name, @{Name='TamanoArchivoGB';Expression={[math]::Round($_.Length/1GB,2)}}
```

Un disco growable de 20 GB puede ocupar inicialmente menos espacio porque sus bloques se incorporan conforme se escriben. El tamaño del archivo no sustituye a la medida de espacio asignado en el sistema de archivos del anfitrión. Tampoco debe suponerse que borrar archivos dentro de Ubuntu reduce automáticamente el VMDK en Windows.

### 5.7 Leer un archivo compartido

Después de activar la carpeta compartida, se crea un archivo de texto en Windows y se comprueba su lectura desde Ubuntu:

```powershell
New-Item -ItemType Directory -Path '.\evidencias' -Force
Set-Content -Path '.\evidencias\prueba.txt' -Value 'Archivo compartido de la Unidad 5'
```

```bash
vmware-hgfsclient
cat /mnt/hgfs/evidencias/prueba.txt
```

La lectura debe mostrar `Archivo compartido de la Unidad 5`. Como el recurso se configuró en modo solo lectura, el invitado puede consumir los archivos sin modificarlos en el anfitrión. Esta comprobación valida la integración de VMware Tools; no depende de que exista una ruta IP entre las dos máquinas.

## 6. Análisis y conclusiones

El diseño establece que bridge integra el frontal A en la LAN física, NAT permite salida del frontal B sin exposición entrante directa y host-only comunica los backend con su frontend y el anfitrión. La ausencia de gateway limita la salida de cada backend. Los dos entornos se ejecutan de forma secuencial para respetar los 8 GB de RAM del host. La conectividad debe evaluarse junto con la tabla de rutas, las reglas de firewall y la dirección de escucha del servicio. Un fallo de ping aislado no demuestra por sí solo segmentación correcta.

## 7. Referencias

Véase `fuentes.md` para enlaces completos a la documentación oficial.

