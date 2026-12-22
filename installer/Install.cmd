@echo off
rem Double-click to install or update the F/A-18C Land Navigation Mod.
rem Windows asks for admin rights only if the DCS folder needs them.
setlocal
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" %*
echo.
pause
