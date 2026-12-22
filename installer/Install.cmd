@echo off
rem Double-click to install or update the CF-188 mod.
rem Windows asks for admin rights only if the DCS folder needs them.
setlocal
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" %*
echo.
pause
