@echo off
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\setup_pronunciation_phone.ps1" %*
if errorlevel 1 pause
