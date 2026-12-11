# Tarea 5.1 · Estudio analítico de arquitecturas de virtualización

**Unidad 5: Virtualización**  
**Alumno:** Edwin Montemayor Medrano  
**Matrícula:** I23050348  
**Docente:** Miguel Ruben Riojas  
**Semestre:** 7.º  
**Fecha:** 10 de diciembre de 2026

## Índice

1. Marco analítico
2. Diagramas de arquitectura
3. Tabla comparativa técnica
4. Interpretación y elección por escala
5. Conclusión
6. Referencias

## 1. Marco analítico

La virtualización permite ejecutar varias máquinas virtuales (VM) sobre un equipo físico. El hipervisor reparte CPU, memoria, almacenamiento y dispositivos virtuales; cada VM arranca un sistema operativo y kernel propios. La virtualización asistida por hardware (Intel VT-x/AMD-V y traducción de memoria de segundo nivel) reduce el costo de ejecutar instrucciones y aislar memoria. La sobrecarga real depende del tipo de carga, de la contención y del controlador virtual usado. [1][8]

**Tipo 1 o bare metal:** el hipervisor administra directamente el hardware, sin un sistema anfitrión de propósito general por debajo. Ejemplos: VMware ESXi, Proxmox VE (plataforma basada en Linux/KVM) y Microsoft Hyper-V. En Hyper-V, el sistema de administración se ejecuta en una partición raíz, por lo que el dibujo simplificado no significa que no exista ese componente. [1][6]

**Tipo 2 u hospedado:** el programa de virtualización se instala sobre un sistema anfitrión. Ejemplos: VMware Workstation/Player y Oracle VirtualBox. La ruta de E/S pasa por componentes del anfitrión; esto facilita el uso en un portátil o equipo de laboratorio, pero el anfitrión consume recursos y añade una dependencia operativa. [2][4]

**KVM/QEMU requiere una clasificación matizada.** KVM ejecuta la virtualización de CPU en el kernel Linux y QEMU aporta emulación y dispositivos en espacio de usuario. Puede describirse como hipervisor integrado en el kernel o como una arquitectura híbrida. Ponerlo sin matices junto a VirtualBox como “Tipo 2” oculta esa diferencia; Proxmox VE usa precisamente KVM/QEMU para sus VM. [1][8]

**Contenedores:** aíslan procesos y recursos, pero comparten el kernel del sistema anfitrión. Tienen menor costo de arranque y densidad alta; no sustituyen a una VM cuando se necesita un kernel distinto o una frontera de aislamiento equivalente a la de una VM. En Windows/macOS, los contenedores Linux suelen ejecutarse dentro de una VM Linux. [9]

## 2. Diagramas de arquitectura

```text
TIPO 1 (ESXi / Proxmox VE / Hyper-V)
┌───────────────┐ ┌───────────────┐
│ VM A: SO + app │ │ VM B: SO + app │
└───────┬───────┘ └───────┬───────┘
        └─────────┬─────────┘
     Hipervisor / capa de virtualización
        Hardware físico: CPU, RAM, NIC, discos

TIPO 2 (VMware Workstation / VirtualBox)
┌───────────────┐ ┌───────────────┐
│ VM A: SO + app │ │ VM B: SO + app │
└───────┬───────┘ └───────┬───────┘
      Programa de virtualización
      SO anfitrión y sus controladores
      Hardware físico

CONTENEDORES
┌───────────┐ ┌───────────┐
│ App + libs│ │ App + libs│
└─────┬─────┘ └─────┬─────┘
      Motor / runtime de contenedores
      Kernel compartido del anfitrión
      Hardware físico
```

## 3. Tabla comparativa técnica

| Plataforma | Arquitectura | Sobrecarga de hardware | Memoria: overcommit / ballooning | Almacenamiento compartido | Rendimiento de red |
|---|---|---|---|---|---|
| VMware ESXi | Tipo 1 | Baja en condiciones comparables; depende de E/S y contención | Técnicas de recuperación y sobreasignación; el ballooning necesita VMware Tools | Sí: datastores compartidos según diseño/licencia | Alto con adaptadores paravirtualizados y red bien configurada |
| Proxmox VE (KVM/QEMU) | Tipo 1 práctico, kernel Linux | Baja con aceleración KVM y VirtIO | Ballooning y asignación de RAM; vigilar swapping y presión de memoria | Sí: NFS, iSCSI, Ceph y otros backends | Alto con VirtIO, multiqueue y bridge |
| Microsoft Hyper-V | Tipo 1 con partición raíz | Baja; varía con la carga del host | Dynamic Memory ajusta memoria dentro de límites configurados | Sí: SMB 3 y almacenamiento de clúster según despliegue | Alto con adaptador sintético y vSwitch |
| VMware Workstation / Player | Tipo 2 | Mayor dependencia del SO anfitrión; no implica un porcentaje fijo | Asignación por VM; la sobreasignación se ve limitada por RAM y paginación del anfitrión | Carpetas compartidas; no equivale a un datastore de clúster | Bueno para laboratorio; bridge, NAT y host-only |
| Oracle VirtualBox | Tipo 2 | Dependencia del SO anfitrión; sensible al controlador y a la carga | Soporta ballooning en hosts de 64 bits con Guest Additions; no habilitado por defecto | Carpetas compartidas; almacenamiento en red a través del anfitrión o invitado | Bueno para laboratorio; VirtIO y modo bridge/NAT/host-only |
| KVM/QEMU + libvirt | Kernel Linux + QEMU; híbrido | Baja con KVM y VirtIO; emulación completa cuesta más | Ballooning VirtIO y políticas de sobreasignación | Sí, según backend Linux/libvirt | Alto con VirtIO y bridge/OVS |
| Contenedores de SO | Kernel compartido | Muy baja para iniciar y ejecutar procesos; no emulan hardware completo | Límites de memoria/cgroups; no ballooning de VM | Volúmenes, bind mounts y almacenamiento de red | Cercano a procesos del host, sujeto a overlay y políticas |

**Nota metodológica:** “bajo”, “alto” y “bueno” son apreciaciones arquitectónicas, no resultados medidos. Una comparación válida de throughput y latencia exige hardware, imagen invitada, drivers, tamaño de paquete y carga idénticos. “Compartido” diferencia un datastore usado por varios hosts de una carpeta anfitrión-invitado. [1][2][4][5][6]

## 4. Interpretación y elección por escala

- **Equipo personal o aula:** VMware Workstation es adecuado para montar y desmontar laboratorios con redes bridge, NAT y host-only. VirtualBox ofrece un perfil parecido. La comodidad del escritorio pesa más que la administración centralizada. [2][3][5]
- **Pequeña empresa con uno o pocos hosts:** Proxmox VE o Hyper-V aportan gestión de VM de servidor y opciones de almacenamiento compartido. La decisión depende de experiencia del equipo, compatibilidad de invitados, respaldo y presupuesto. [1][6]
- **Empresa mediana o grande:** ESXi/vSphere, Proxmox VE o Hyper-V en clúster se evalúan con criterios de disponibilidad, migración, soporte, licencias, almacenamiento y operaciones. El tipo de hipervisor por sí solo no garantiza mayor rendimiento. [1][6]
- **Servicios empaquetados y despliegue rápido:** contenedores son útiles cuando las aplicaciones pueden compartir kernel; para sistemas operativos distintos o aislamiento de servidor completo convienen VM. [9]

**Precisión de ciclo de vida:** Hyper-V Server 2019 es un producto específico cuyo soporte extendido termina en enero de 2029; no debe confundirse con el rol Hyper-V de Windows Server. [7]

## 5. Conclusión

El criterio principal no es una etiqueta de “Tipo 1” o “Tipo 2”, sino la combinación de aislamiento, operación, memoria, red, almacenamiento y disponibilidad requerida. Para el laboratorio del alumno, VMware Workstation permite observar con claridad la red virtual y comparar su arquitectura hospedada con ESXi o Proxmox VE. Para producción, la selección exige pruebas de carga y diseño de respaldo y continuidad.

## 6. Referencias

Véase `fuentes.md` para enlaces completos a la documentación oficial [1]–[9].

