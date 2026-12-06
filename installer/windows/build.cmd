@echo off
rem Builds the Windows setup program into dist\ (see build.ps1).
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0build.ps1" %*
pause
