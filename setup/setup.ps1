# Windows: right-click > Run with PowerShell, or
#   powershell -ExecutionPolicy Bypass -File setup\setup.ps1
# Downloads the pinned Godot into tools\godot\ and checks its SHA-256 (setup\pins.txt).
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
Set-Location (Join-Path $PSScriptRoot '..')
New-Item -ItemType Directory -Force .cache, tools\godot | Out-Null
$name, $url, $sha = (Get-Content setup\pins.txt | Where-Object { $_ -like 'godot-windows|*' }).Split('|')
$file = Join-Path .cache ([IO.Path]::GetFileName($url))
if (-not ((Test-Path $file) -and ((Get-FileHash $file -Algorithm SHA256).Hash -eq $sha.ToUpper()))) {
  Write-Host 'Downloading Godot'
  Invoke-WebRequest -Uri $url -OutFile $file
}
if ((Get-FileHash $file -Algorithm SHA256).Hash -ne $sha.ToUpper()) { throw 'Checksum mismatch' }
Expand-Archive -Force $file tools\godot
Write-Host 'Done. Double-click play.bat to play, or edit.bat to open the project.'
