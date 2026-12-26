@echo off
chcp 65001 >nul
powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\oneclick_flash_p60art.ps1" -ValidateOnly
echo.
pause
