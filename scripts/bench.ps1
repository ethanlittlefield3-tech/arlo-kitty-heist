# Measures frame times on this machine and prints a table (also as build\bench.json).
#   powershell -ExecutionPolicy Bypass -File scripts\bench.ps1 --sweep
#   powershell -ExecutionPolicy Bypass -File scripts\bench.ps1 --scene=res://flow/main.tscn --sweep
$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')
New-Item -ItemType Directory -Force build, build\shots | Out-Null
$godot = Get-ChildItem tools\godot\Godot_v*_console.exe -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $godot) { $godot = Get-ChildItem tools\godot\Godot_v*.exe | Select-Object -First 1 }
$out = (Join-Path (Get-Location) 'build\bench.json') -replace '\\', '/'
$shots = (Join-Path (Get-Location) 'build\shots') -replace '\\', '/'
& $godot.FullName --path . res://core/bench.tscn -- "--out=$out" "--shots=$shots" @args 2>&1 | Tee-Object build\bench.txt
