@echo off
rem Double-click to run scripts\windows\start.ps1 (AgriGenius). The window stays open so you can read the result.
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\windows\start.ps1" %*
echo.
pause
