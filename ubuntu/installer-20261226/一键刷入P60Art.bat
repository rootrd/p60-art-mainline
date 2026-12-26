@echo off
chcp 65001 >nul
net session >nul 2>&1
if errorlevel 1 (
  powershell -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)
powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\oneclick_flash_p60art.ps1"
echo.
pause
