@echo off
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0meter.ps1" -Samples 3 -IntervalMs 1000
echo.
pause
