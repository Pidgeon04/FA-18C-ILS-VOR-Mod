@echo off
rem Double-click to make two mod archives for OvGME, with and without the steering circle. It changes nothing in DCS.
setlocal
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" -MakeOvGME "%~dp0." %*
echo.
pause
