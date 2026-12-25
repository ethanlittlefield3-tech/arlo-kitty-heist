@echo off
rem Opens the Godot editor on this project. Run setup\setup.ps1 once first.
start "" "%~dp0tools\godot\Godot_v4.8-stable_win64.exe" --path "%~dp0." -e
