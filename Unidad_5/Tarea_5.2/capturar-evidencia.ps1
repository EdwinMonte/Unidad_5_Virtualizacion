param(
  [ValidateSet('A','B')][string]$Entorno = 'A',
  [string]$Carpeta = (Join-Path $PSScriptRoot 'evidencias')
)
$ErrorActionPreference = 'Continue'
$octet = if ($Entorno -eq 'A') { '52' } else { '53' }
$front = "172.28.$octet.10"
$back = "172.28.$octet.20"
New-Item -ItemType Directory -Path $Carpeta -Force | Out-Null
$file = Join-Path $Carpeta ("pruebas-$Entorno-" + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.txt')
"Entorno $Entorno - $(Get-Date -Format o)" | Out-File $file -Encoding utf8
"=== Interfaces Windows ===" | Out-File $file -Append
Get-NetIPConfiguration | Out-String | Out-File $file -Append
"=== Tabla de rutas Windows ===" | Out-File $file -Append
route print | Out-File $file -Append
foreach ($ip in @($front,$back)) {
  "=== $ip ping ===" | Out-File $file -Append
  ping -n 4 $ip | Out-File $file -Append
  "=== $ip TCP 8080 ===" | Out-File $file -Append
  Test-NetConnection $ip -Port 8080 | Out-String | Out-File $file -Append
  "=== $ip HTTP ===" | Out-File $file -Append
  try { (Invoke-WebRequest -Uri "http://${ip}:8080/" -UseBasicParsing -TimeoutSec 8).Content | Out-File $file -Append } catch { $_.Exception.Message | Out-File $file -Append }
  "=== $ip tracert ===" | Out-File $file -Append
  tracert -d -h 5 -w 500 $ip | Out-File $file -Append
}
Write-Host "Evidencia guardada: $file"

