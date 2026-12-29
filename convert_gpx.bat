@echo off
rem Makes a track from a GPS file:
rem   convert_gpx.bat <file.gpx> "<track name>" [options]
rem You can also drop a GPX file on this file and type a name.
rem For a ride of several laps on one loop, --laps average makes one accurate lap,
rem and --turn clockwise^|counterclockwise sets its direction.
rem --from, --to and --skip use only a part of the ride, in minutes after its start.
rem Options: --mood summer^|autumn^|evening, --loop yes^|no^|turn, --smooth <m>, --smooth-height <m>,
rem --start <min>, --with <another recording of the same ride.gpx>, see tools\convert_gpx.gd
rem Edit GODOT if you move or update Godot.
setlocal
set "GODOT=%~dp0..\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe"

if not exist "%GODOT%" (
    echo Godot was not found at:
    echo   %GODOT%
    echo Edit the GODOT line in convert_gpx.bat to point to it.
    pause
    exit /b 1
)
if "%~1"=="" (
    echo Use: convert_gpx.bat ^<file.gpx^> "^<track name^>" [--mood summer^|autumn^|evening]
    echo      [--loop yes^|no^|turn] [--smooth ^<m^>] [--smooth-height ^<m^>]
    echo      [--from ^<min^>] [--to ^<min^>] [--skip ^<min^>-^<min^>] [--start ^<min^>]
    echo      [--with ^<file.gpx^>]
    echo      [--laps average [--turn clockwise^|counterclockwise]] [--public yes]
    pause
    exit /b 1
)

rem A fresh copy of the project has to be imported once before it can run.
if not exist "%~dp0.godot\global_script_class_cache.cfg" (
    echo Preparing the project for first use...
    "%GODOT%" --headless --path "%~dp0." --import
)

if not "%~2"=="" (
    "%GODOT%" --headless --path "%~dp0." --script res://tools/convert_gpx.gd -- %*
    exit /b
)
set "NAME="
set /p "NAME=Name of the track: "
if "%NAME%"=="" exit /b 1
"%GODOT%" --headless --path "%~dp0." --script res://tools/convert_gpx.gd -- "%~f1" "%NAME%"
pause
