@echo off
cd /d "%~dp0"
echo 将默认输出设备的默认格式改回 384000 Hz / 32-bit（修复前的设置）。
echo 注意：改回去以后，本游戏会再次没有声音。
echo.
pause
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0setformat.ps1" -Rate 384000 -Bits 32
echo.
pause
