@echo off
setlocal
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0start-multi-mic-recorder.ps1"
if errorlevel 1 (
  echo.
  echo The recorder did not start successfully.
  pause
)
