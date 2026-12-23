@echo off
rem Older desktop shortcuts point at this entry point. Opening the app now shows profiles.
if "%~1"=="" (
    call "%~dp0Configure-Settee.cmd"
) else (
    call "%~dp0Play-Settee.cmd" %*
)
