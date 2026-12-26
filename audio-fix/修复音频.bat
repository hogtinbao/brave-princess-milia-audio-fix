@echo off
cd /d "%~dp0"
echo 正在把默认输出设备改成 48000 Hz / 24-bit ...
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0setformat.ps1" -Rate 48000 -Bits 24
echo.
echo 完成。请重启游戏；如仍无声，可再试 48000/16：
echo   powershell -ExecutionPolicy Bypass -File setformat.ps1 -Bits 16
echo.
pause
