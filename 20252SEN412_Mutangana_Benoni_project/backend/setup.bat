@echo off
rem One-time setup for the backend: installs packages, creates .env if missing, builds the database.
cd /d "%~dp0"
echo.
echo === 1/4 Checking Node ===
node -v || (echo Node.js is not installed. Install it from https://nodejs.org and run this again. & pause & exit /b 1)

echo.
echo === 2/4 Installing packages ===
call npm install || (echo npm install failed & pause & exit /b 1)

echo.
echo === 3/4 Checking .env ===
if not exist .env (
  copy .env.example .env >nul
  echo A new .env was created from .env.example.
  echo Open backend\.env in Notepad, set ORACLE_PASSWORD and the two JWT secrets, save it, then run setup.bat again.
  notepad .env
  pause
  exit /b 0
)
echo .env found.

echo.
echo === 4/4 Creating the database tables and packages ===
echo WARNING: this erases all existing data in the revision schema.
set /p OK=Type YES to continue: 
if /i not "%OK%"=="YES" (echo Cancelled. & pause & exit /b 0)
call npm run db:reset || (echo Database install failed. Copy the error and send it to Claude. & pause & exit /b 1)

echo.
set /p MAKEADMIN=Create an admin account now? (y/n): 
if /i "%MAKEADMIN%"=="y" (
  set /p AEMAIL=Admin email: 
  set /p APASS=Admin password (8+ characters): 
  call npm run admin:create -- "%AEMAIL%" "%APASS%"
)

echo.
echo Setup finished. Now double-click start-backend.bat
pause
