@echo off
rem Runs the game: fetches the newest version, gets it ready, starts it. Run setup\setup.ps1 once first.
rem The brackets matter: the fetch may replace this very file while it runs.
setlocal
cd /d "%~dp0"
set "GIT_TERMINAL_PROMPT=0"
(
  if exist .git (
    echo Looking for a newer version...
    git pull --ff-only --quiet 2>nul
  )
  call scripts\start.bat %*
  exit /b
)
