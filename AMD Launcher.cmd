@echo off
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0AMD Launcher.ps1" %*
rem An error the launcher could not show itself (exit 1 or 2) stays on screen; 3 was shown already.
if errorlevel 1 if not errorlevel 3 pause
