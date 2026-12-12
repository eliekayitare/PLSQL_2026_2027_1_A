@echo off
cd /d "%~dp0"
title Revision Assistant - backend (port 5000)
echo Make sure the Oracle database is running. Starting the backend...
call npm run dev
pause
