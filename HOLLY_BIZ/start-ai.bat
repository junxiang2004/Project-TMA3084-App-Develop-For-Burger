@echo off
cd /d "%~dp0functions"
call npm.cmd run serve
pause