@echo off
start "" powershell.exe -WindowStyle Hidden -NoLogo -NoProfile -STA -ExecutionPolicy RemoteSigned -File "%~dp0Configure-Settee.ps1"
