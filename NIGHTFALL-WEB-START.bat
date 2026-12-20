@echo off
chcp 65001 >nul
title NIGHTFALL WEB LOCAL BRIDGE
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0nightfall-bridge.ps1"
pause
