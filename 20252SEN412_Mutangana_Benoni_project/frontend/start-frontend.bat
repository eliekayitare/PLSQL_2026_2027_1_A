@echo off
cd /d "%~dp0"
title Revision Assistant - frontend
if not exist node_modules (
  echo Installing packages first...
  call npm install || (echo npm install failed & pause & exit /b 1)
)
if not exist .env (
  echo VITE_API_BASE_URL=http://localhost:5000/api> .env
  echo VITE_SOCKET_URL=http://localhost:5000>> .env
  echo Created frontend\.env pointing to the local backend.
)
call npm run dev
pause
