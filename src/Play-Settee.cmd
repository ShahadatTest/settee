@echo off
powershell.exe -NoLogo -NoProfile -STA -ExecutionPolicy RemoteSigned -File "%~dp0Start-Settee.ps1" %*
if errorlevel 1 pause
