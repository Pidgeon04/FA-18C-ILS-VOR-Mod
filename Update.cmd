@echo off
rem Double-click to look for a new version of the F/A-18C ILS VOR Mod on GitHub, and install it.
setlocal
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" -Update %*
echo.
pause
