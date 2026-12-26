@echo off
rem cyberpunk-rdna2 desktop launcher (fallback when the .exe stub is not built/used).
setlocal
start "" /b powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "%~dp0cyberpunk-rdna2-launcher.ps1"
exit /b 0
