@echo off
rem Double-click to remove the F/A-18C Land Navigation Mod.
setlocal
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" -Uninstall %*
echo.
pause
