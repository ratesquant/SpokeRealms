@echo off
rem Gets the latest version of the game from GitHub and starts it.
rem Options go to the game, for example: update.bat --fullscreen
rem Without internet it starts the version you have. It never overwrites your own changes.
rem Edit GODOT if you move or update Godot.
setlocal
set "GODOT=%~dp0..\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe"
set "STAMP=%~dp0.godot\imported_version.txt"

rem The download can replace this file, so start it again afterwards.
if not defined SPOKEREALMS_PULLED (
    set "SPOKEREALMS_PULLED=1"
    echo Getting the latest version...
    git -C "%~dp0." pull --ff-only || (
        echo.
        echo COULD NOT UPDATE, see the message above. Starting the version you have.
        "%SystemRoot%\System32\timeout.exe" /t 8
    )
    call "%~f0" %*
    exit /b
)

rem play.bat explains what to do if Godot is missing.
if not exist "%GODOT%" goto play

rem New pictures, sounds and scripts have to be imported before the game can use them.
set "VERSION="
set "IMPORTED="
for /f %%v in ('git -C "%~dp0." rev-parse HEAD') do set "VERSION=%%v"
if exist "%STAMP%" set /p IMPORTED=<"%STAMP%"
if defined VERSION if "%VERSION%"=="%IMPORTED%" goto play
echo Preparing new files, this can take a minute or two...
"%GODOT%" --headless --path "%~dp0." --import
if errorlevel 1 (
    echo.
    echo PREPARING FAILED, see the messages above. The game may miss something.
    "%SystemRoot%\System32\timeout.exe" /t 8
    goto play
)
>"%STAMP%" echo %VERSION%

:play
call "%~dp0play.bat" %*
