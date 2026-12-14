@echo off
rem Instalator UZ801 Debian 12 (utwardzony) - uruchamia install.ps1
rem   install.bat                 tryb aktualizacja (stick z OpenStick / lk2nd)
rem   install.bat -Tryb pelny     stick z fabrycznym Androidem
rem   install.bat -Klucz C:\sciezka\id_ed25519.pub
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" %*
if errorlevel 1 (echo. & echo Instalacja przerwana - patrz komunikat powyzej. & pause & exit /b 1)
pause
