@echo off
title Rwanda Trade Assistant
set "PY=%LOCALAPPDATA%\Programs\Python\Python314\python.exe"
if not exist "%PY%" set "PY=python"
cd /d "%~dp0app"
echo Starting the website at http://localhost:5000
echo Keep this window open. Close it to stop the website.
echo.
start "" cmd /c "timeout /t 4 >nul & start http://localhost:5000"
"%PY%" app.py
echo.
echo The website stopped.
pause
