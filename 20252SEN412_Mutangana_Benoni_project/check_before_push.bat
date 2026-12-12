@echo off
rem Run from the project root. It changes nothing; it only checks and reports.
setlocal
for /f "delims=" %%b in ('git rev-parse --abbrev-ref HEAD') do set BR=%%b
echo Current branch: %BR%
if /i "%BR%"=="main"   echo STOP: you are on main. Switch to your personal branch.
if /i "%BR%"=="master" echo STOP: you are on master. Switch to your personal branch.
echo.
echo --- Required files ---
for %%f in (README.md docs\RAP_report.pdf analysis\marks_analysis.ipynb analysis\findings_queries.sql backend\database\01_schema.sql backend\database\27_dataset.sql backend\scripts\dataset.js data\raw_marks_simulated.csv) do (
  if exist "%%f" (echo OK       %%f) else (echo MISSING  %%f)
)
dir /b docs\proposal\*.pdf >nul 2>nul && (echo OK       proposal PDF in docs\proposal) || echo MISSING  proposal PDF in docs\proposal
dir /b docs\screenshots\*.png >nul 2>nul && (echo OK       screenshots in docs\screenshots) || echo MISSING  screenshots in docs\screenshots
echo.
echo --- Secrets check ---
git ls-files | findstr /i /r "\.env$ \.env\." | findstr /v /i "\.env\.example" > "%TEMP%\envcheck.txt"
for %%s in ("%TEMP%\envcheck.txt") do if %%~zs GTR 0 (echo STOP: these env files are tracked: & type "%TEMP%\envcheck.txt") else echo OK       no .env file is tracked
echo.
git status --short
echo.
echo If everything above is OK: git add . ^&^& git commit -m "message" ^&^& git push -u origin %BR%
endlocal
