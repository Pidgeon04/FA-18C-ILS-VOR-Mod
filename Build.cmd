@echo off
rem Double-click to build the mod with Visual Studio and, if you like, install it.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0installer\build.ps1" %*
echo.
pause
