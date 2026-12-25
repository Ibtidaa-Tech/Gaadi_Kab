@echo off
rem Puts the app on the phone connected by USB.
cd /d "%~dp0"
if not exist lib\firebase_options.dart (
  echo Run setup.bat first.
  exit /b 1
)
call flutter pub get || exit /b 1
call flutter run --release
