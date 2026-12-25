@echo off
rem Run once: connects this app to your Firebase project gaadi-kab.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\setup.ps1" %*
exit /b %ERRORLEVEL%
