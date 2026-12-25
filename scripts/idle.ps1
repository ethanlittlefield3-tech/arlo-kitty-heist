# Does Windows slow the game down when nobody touches keyboard and mouse (playing with a
# controller), and does telling it not to help? Takes 45 seconds; leave the machine alone.
#   powershell -ExecutionPolicy Bypass -File scripts\idle.ps1
$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')
New-Item -ItemType Directory -Force build | Out-Null
$godot = Get-ChildItem tools\godot\Godot_v*.exe | Where-Object { $_.Name -notmatch 'console' } | Select-Object -First 1
Add-Type -Namespace Win -Name Power -MemberDefinition @'
[System.Runtime.InteropServices.StructLayout(System.Runtime.InteropServices.LayoutKind.Sequential)] public struct State { public uint Version; public uint Control; public uint On; }
[System.Runtime.InteropServices.DllImport("kernel32.dll", SetLastError = true)] public static extern bool SetProcessInformation(System.IntPtr process, int kind, ref State state, int size);
'@
foreach ($told in $false, $true) {
  $out = Join-Path (Get-Location) "build\idle_$told.txt"
  $p = Start-Process $godot.FullName -ArgumentList '--path', '.', '--script', 'res://tests/speed/idle.gd' -PassThru -RedirectStandardOutput $out
  if ($told) {
    # Only this one process, only while it runs: full speed whatever Windows thinks of it.
    $s = New-Object Win.Power+State
    $s.Version = 1; $s.Control = 1; $s.On = 0
    $ok = [Win.Power]::SetProcessInformation($p.Handle, 4, [ref]$s, 12)
    "Told Windows not to slow it down: $ok"
  } else { 'As Windows likes it:' }
  $p.WaitForExit()
  (Get-Content $out | Where-Object { $_ -match '^IDLE' } | ForEach-Object { $_ -replace '^IDLE ', '' }) -join '   '
}
