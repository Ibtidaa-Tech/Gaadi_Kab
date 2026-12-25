@echo off
rem Builds the signed .aab for Google Play. Uses your key in %%USERPROFILE%%\IbtidaaKeys
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\release.ps1" %*
exit /b %ERRORLEVEL%
