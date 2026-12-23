@echo off
powershell.exe -NoLogo -NoProfile -STA -ExecutionPolicy RemoteSigned -File "%~dp0Start-CouchSplit.ps1" %*
if errorlevel 1 pause
