# BREACH

A sample PC game made with Godot 4.8 and Jolt physics. You wear a small, fast exo and take apart much bigger robots with tools and the city itself. First person, solo, keyboard and mouse or an Xbox controller.

**Move:** grapple, thrust, double jump, wall kick. **Fight:** a piledriver that also drives rail spikes, a Rebound Plate that stores the hits it takes, a tether, a gravity puck, a resonator, a magnet palm, and the grapple as a wrecking ball. No guns. **Against:** Bulwark, Paver, Hive Truck, Kites, Balloonist, Hornet, Magpie and the Landlord. **In:** one city block that breaks.

## Play it from this folder (Windows)
1. Right-click `setup\setup.ps1` > Run with PowerShell. It downloads Godot into `tools\` and checks it.
2. Double-click `play.bat`. It fetches the newest version, gets it ready (the first time takes a minute) and starts the game.

Linux: `bash setup/setup.sh`, then `tools/godot/godot --path .`

## Work on it
Read [docs/INTERFACES.md](docs/INTERFACES.md) first. Tests: `bash scripts/test.sh`. A picture without a graphics card: `bash scripts/shot.sh res://flow/main.tscn out.png`.
