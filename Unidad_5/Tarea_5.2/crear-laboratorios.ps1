param(
  [Parameter(Mandatory=$true)][string]$IsoPath,
  [string]$OutputRoot = (Join-Path $PSScriptRoot 'maquinas'),
  [string]$DiskManagerPath,
  [ValidateRange(1,4)][int]$WebCpu = 2,
  [ValidateRange(1,4)][int]$BackendCpu = 1,
  [ValidateRange(1024,4096)][int]$WebMemoryMB = 1536,
  [ValidateRange(768,4096)][int]$BackendMemoryMB = 1024
)

$ErrorActionPreference = 'Stop'
$iso = (Resolve-Path -LiteralPath $IsoPath).Path
if (-not $DiskManagerPath) {
  $candidates = @(
    'C:\Program Files (x86)\VMware\VMware Workstation\vmware-vdiskmanager.exe',
    'C:\Program Files\VMware\VMware Workstation\vmware-vdiskmanager.exe'
  )
  $DiskManagerPath = $candidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
}
if (-not $DiskManagerPath -or -not (Test-Path -LiteralPath $DiskManagerPath)) {
  throw 'No se encontró vmware-vdiskmanager.exe. Indica -DiskManagerPath.'
}

$vms = @(
  @{ Name='A-web';     Network='bridged'; Vmnet='VMnet2'; Cpu=$WebCpu;     Memory=$WebMemoryMB;     DiskGB=20 },
  @{ Name='A-backend'; Network='custom';  Vmnet='VMnet2'; Cpu=$BackendCpu; Memory=$BackendMemoryMB; DiskGB=16 },
  @{ Name='B-web';     Network='nat';     Vmnet='VMnet3'; Cpu=$WebCpu;     Memory=$WebMemoryMB;     DiskGB=20 },
  @{ Name='B-backend'; Network='custom';  Vmnet='VMnet3'; Cpu=$BackendCpu; Memory=$BackendMemoryMB; DiskGB=16 }
)

New-Item -ItemType Directory -Path $OutputRoot -Force | Out-Null
foreach ($vm in $vms) {
  $dir = Join-Path $OutputRoot $vm.Name
  $vmx = Join-Path $dir ($vm.Name + '.vmx')
  $disk = Join-Path $dir ($vm.Name + '.vmdk')
  if (Test-Path -LiteralPath $vmx) { throw "Ya existe $vmx. No se sobrescribirá una VM." }
  New-Item -ItemType Directory -Path $dir -Force | Out-Null
  if (-not (Test-Path -LiteralPath $disk)) {
    & $DiskManagerPath -c -s "$($vm.DiskGB)GB" -a lsilogic -t 0 $disk
    if ($LASTEXITCODE -ne 0) { throw "Falló la creación del disco para $($vm.Name)." }
  }
  $diskName = Split-Path -Leaf $disk
  $isoVmx = $iso.Replace('\','/')
  $lines = @(
    '.encoding = "UTF-8"',
    'config.version = "8"',
    'virtualHW.version = "19"',
    "displayName = `"$($vm.Name)`"",
    'guestOS = "ubuntu-64"',
    'firmware = "efi"',
    "memsize = `"$($vm.Memory)`"",
    "numvcpus = `"$($vm.Cpu)`"",
    'scsi0.present = "TRUE"',
    'scsi0.virtualDev = "lsilogic"',
    'scsi0:0.present = "TRUE"',
    "scsi0:0.fileName = `"$diskName`"",
    'ide1:0.present = "TRUE"',
    'ide1:0.deviceType = "cdrom-image"',
    "ide1:0.fileName = `"$isoVmx`"",
    'ethernet0.present = "TRUE"',
    'ethernet0.virtualDev = "vmxnet3"',
    'ethernet0.addressType = "generated"',
    "ethernet0.connectionType = `"$($vm.Network)`""
  )
  if ($vm.Name.EndsWith('-web')) {
    $lines += @(
      'ethernet1.present = "TRUE"',
      'ethernet1.virtualDev = "vmxnet3"',
      'ethernet1.addressType = "generated"',
      'ethernet1.connectionType = "custom"',
      "ethernet1.vnet = `"$($vm.Vmnet)`""
    )
  } else {
    $lines += "ethernet0.vnet = `"$($vm.Vmnet)`""
  }
  [System.IO.File]::WriteAllLines($vmx, $lines, [System.Text.UTF8Encoding]::new($false))
  Write-Host "Creada: $vmx"
}
Write-Host 'Abre los .vmx en Workstation. Instala Ubuntu y configura las IP privadas siguiendo README.md.'

