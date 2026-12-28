@echo off
rem Starts the game in debug mode, for testing: without a paired power meter the Up and Down
rem keys set the power, and rides with keyboard power are shown and count for the records.
call "%~dp0play.bat" --debug-mode %*
