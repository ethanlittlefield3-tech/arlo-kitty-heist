@echo off
rem Starts the game that is here. After a new version it gets that ready first. play.bat calls it.
setlocal
cd /d "%~dp0.."
set "G=tools\godot\Godot_v4.8-stable_win64.exe"
if not exist "%G%" (
  echo Godot is not here yet. Run setup\setup.ps1 first.
  pause
  exit /b 1
)
set "HEAD=none"
if exist .git\refs\heads\main set /p HEAD=<.git\refs\heads\main
for /f %%i in ('git rev-parse HEAD 2^>nul') do set "HEAD=%%i"
set "LAST="
if exist .godot\ready_for.txt set /p LAST=<.godot\ready_for.txt
if "%HEAD%"=="%LAST%" goto run
echo Getting the new version ready. This takes a few seconds, sometimes a minute...
start "" /wait "%G%" --headless --path . --import
if not exist .godot mkdir .godot
>.godot\ready_for.txt echo %HEAD%
:run
start "" "%G%" --path . %*
