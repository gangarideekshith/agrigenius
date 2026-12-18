@echo off
rem Double-click to run scripts\windows\status.ps1 (AgriGenius). The window stays open so you can read the result.
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\windows\status.ps1" %*
echo.
pause
