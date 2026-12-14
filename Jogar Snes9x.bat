@echo off
powershell -ExecutionPolicy Bypass -File "%~dp0sync-snes9x.ps1"
if errorlevel 1 pause
