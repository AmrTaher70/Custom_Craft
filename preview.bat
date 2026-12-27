@echo off
rem Shares the app with the team. See tool\preview.dart for the options.
cd /d "%~dp0"
title Custom Craft preview
call dart run tool/preview.dart %*
echo.
pause
