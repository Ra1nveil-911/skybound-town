@echo off
setlocal
set "GODOT=%~dp0..\Godot\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT%" (
  echo Godot editor executable is missing.
  pause
  exit /b 1
)
start "" "%GODOT%" --path "%~dp0."
