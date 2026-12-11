param(
  [Parameter(Mandatory=$true)][ValidateSet('A','B')][string]$Entorno,
  [Parameter(Mandatory=$true)][ValidateSet('iniciar','apagar')][string]$Accion,
  [string]$OutputRoot = (Join-Path $PSScriptRoot 'maquinas'),
  [string]$VmrunPath
)
$ErrorActionPreference = 'Stop'
if (-not $VmrunPath) {
  $VmrunPath = @(
    'C:\Program Files (x86)\VMware\VMware Workstation\vmrun.exe',
    'C:\Program Files\VMware\VMware Workstation\vmrun.exe'
  ) | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
}
if (-not $VmrunPath -or -not (Test-Path -LiteralPath $VmrunPath)) { throw 'No se encontró vmrun.exe. Indica -VmrunPath.' }
$other = if ($Entorno -eq 'A') { 'B' } else { 'A' }
$names = if ($Accion -eq 'iniciar') { @("$Entorno-backend", "$Entorno-web") } else { @("$Entorno-web", "$Entorno-backend") }
$running = @(& $VmrunPath -T ws list)
if ($LASTEXITCODE -ne 0) { throw 'No se pudo consultar la lista de VM encendidas.' }
if ($Accion -eq 'iniciar') {
  foreach ($name in @("$other-web", "$other-backend")) {
    $path = Join-Path (Join-Path $OutputRoot $name) "$name.vmx"
    if ($running -contains $path) { throw "Apaga primero $name para respetar el límite de 8 GB RAM." }
  }
}
foreach ($name in $names) {
  $path = Join-Path (Join-Path $OutputRoot $name) "$name.vmx"
  if (-not (Test-Path -LiteralPath $path)) { throw "No existe $path" }
  if ($Accion -eq 'iniciar' -and $running -notcontains $path) {
    & $VmrunPath -T ws start $path nogui
    if ($LASTEXITCODE -ne 0) { throw "No se pudo iniciar $name" }
  }
  if ($Accion -eq 'apagar' -and $running -contains $path) {
    & $VmrunPath -T ws stop $path soft
    if ($LASTEXITCODE -ne 0) { throw "No se pudo apagar $name de forma ordenada" }
  }
}
Write-Host "$Accion del entorno $Entorno completado."

