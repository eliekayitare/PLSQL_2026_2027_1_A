@echo off
rem Collects version info so Claude can finish the Oracle setup. Writes check-env.txt next to this file.
cd /d "%~dp0"
set OUT=check-env.txt
echo === node > %OUT%
node -v >> %OUT% 2>&1
echo === npm >> %OUT%
call npm -v >> %OUT% 2>&1
echo === sqlplus >> %OUT%
where sqlplus >> %OUT% 2>&1
echo exit | sqlplus -v >> %OUT% 2>&1
echo === listener >> %OUT%
lsnrctl status >> %OUT% 2>&1
echo === oracle services >> %OUT%
sc query state= all | findstr /i "Oracle" >> %OUT% 2>&1
echo === ORACLE env >> %OUT%
set ORACLE >> %OUT% 2>&1
echo === backend env keys present (names only) >> %OUT%
if exist .env (findstr /b /r "[A-Z_]*=" .env | for /f "delims==" %%a in ('more') do @echo %%a >> %OUT%) else echo no .env >> %OUT%
echo === node_modules >> %OUT%
if exist node_modules (echo present >> %OUT%) else (echo missing >> %OUT%)
echo done >> %OUT%
echo Finished. You can close this window.
pause
