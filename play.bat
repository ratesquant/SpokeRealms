@echo off
rem Starts the SpokeRealms demo. Edit GODOT if you move or update Godot.
setlocal
set "GODOT=%~dp0..\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64.exe"

if not exist "%GODOT%" (
    echo Godot was not found at:
    echo   %GODOT%
    echo Edit the GODOT line in play.bat to point to it.
    pause
    exit /b 1
)

rem A fresh copy of the project has to be imported once before it can run.
if not exist "%~dp0.godot\global_script_class_cache.cfg" (
    echo Preparing the project for first use...
    "%GODOT%" --headless --path "%~dp0." --import
)

start "" "%GODOT%" --path "%~dp0." %*
