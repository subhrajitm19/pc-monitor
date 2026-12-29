@echo off
rem Asks for administrator rights, then runs install.ps1 from this folder.
title PC Monitor
set "ps=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%~dp0install.ps1" goto zip
echo Windows asks for permission. Choose Yes.
"%ps%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" -Ask
if not "%errorlevel%"=="0" goto blocked
exit /b 0
:zip
echo Extract the ZIP first, then open Install.bat in the new folder.
pause >nul
exit /b 1
:blocked
echo Windows stopped the setup before it began. Security software or a company rule may block scripts.
pause >nul
exit /b 1
