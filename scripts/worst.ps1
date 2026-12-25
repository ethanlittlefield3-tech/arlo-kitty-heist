# The worst the game can ask of this machine, as a table (also in build\worst.txt).
#   powershell -ExecutionPolicy Bypass -File scripts\worst.ps1
#   powershell -ExecutionPolicy Bypass -File scripts\worst.ps1 -Only tour,half -Levels high
#   ... -Vsync    at the screen's pace, as the game runs (without it: as fast as it can)
# Every row is a run of its own of about 7 seconds: Windows slows this laptop down 8 seconds
# after the last touch, and the card then runs at another clock. All of it takes 80 seconds.
param([string[]]$Only = @('stand', 'robots', 'one', 'half', 'storm', 'rest', 'tour'), [string[]]$Levels = @('high'), [double]$Secs = 0.55, [switch]$Vsync)
$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')
New-Item -ItemType Directory -Force build | Out-Null
$godot = Get-ChildItem tools\godot\Godot_v*_console.exe -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $godot) { $godot = Get-ChildItem tools\godot\Godot_v*.exe | Select-Object -First 1 }
$runs = @(@('stand', 'low'), @('stand', 'medium')) + @($Only | ForEach-Object { $s = $_; $Levels | ForEach-Object { , @($s, $_) } })
if ($PSBoundParameters.ContainsKey('Only')) { $runs = @($Only | ForEach-Object { $s = $_; $Levels | ForEach-Object { , @($s, $_) } }) }
$slow = @(); $all = @(); $head = $false
foreach ($r in $runs) {
  $ErrorActionPreference = 'Continue'
  $words = @("--only=$($r[0])", "--quality=$($r[1])", "--secs=$Secs")
  if ($Vsync) { $words += '--vsync' }
  $said = & $godot.FullName --path . --fullscreen res://tests/speed/worst.tscn -- $words 2>&1 | ForEach-Object { "$_" }
  $ErrorActionPreference = 'Stop'
  $all += $said
  if (-not $head) { $said | Where-Object { $_ -match '^(ON|HEAD) ' } | ForEach-Object { $_ -replace '^(ON|HEAD) ', '' }; $head = $true }
  $said | Where-Object { $_ -match '^ROW ' } | ForEach-Object { $_ -replace '^ROW  ', '' }
  $said | Where-Object { $_ -match 'SCRIPT ERROR' } | Select-Object -First 3
  $slow += $said | Where-Object { $_ -match '^SLOW ' }
}
''
'The slowest pictures:'
$slow | ForEach-Object { '  ' + ($_ -replace '^SLOW ', '') }
$all | Set-Content build\worst.txt
