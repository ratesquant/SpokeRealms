@echo off
rem Gets the latest version of the game from GitHub and starts it.
rem Options go to the game, for example: update.bat --fullscreen
rem Without internet it starts the version you have. It never overwrites your own changes.
rem What git and Godot say goes to logs\update_download.log and logs\update_import.log, and is shown
rem only if something fails. (Godot names a few harmless errors of the Bluetooth plugin every time.)
rem Edit GODOT if you move or update Godot.
setlocal
set "GODOT=%~dp0..\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe"
set "STAMP=%~dp0.godot\imported_version.txt"
set "LOGS=%~dp0logs"
if not exist "%LOGS%" mkdir "%LOGS%"
rem Godot must not import what is in there.
if not exist "%LOGS%\.gdignore" type nul >"%LOGS%\.gdignore"

rem The download can replace this file, so start it again afterwards.
if not defined SPOKEREALMS_PULLED (
    set "SPOKEREALMS_PULLED=1"
    echo Getting the latest version...
    git -C "%~dp0." pull --ff-only >"%LOGS%\update_download.log" 2>&1 || (
        type "%LOGS%\update_download.log"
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
"%GODOT%" --headless --path "%~dp0." --import >"%LOGS%\update_import.log" 2>&1
if errorlevel 1 (
    "%SystemRoot%\System32\findstr.exe" "ERROR" "%LOGS%\update_import.log"
    echo.
    echo PREPARING FAILED. The game may miss something. All messages: "%LOGS%\update_import.log"
    "%SystemRoot%\System32\timeout.exe" /t 8
    goto play
)
>"%STAMP%" echo %VERSION%

:play
call "%~dp0play.bat" %*
