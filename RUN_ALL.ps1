# HumanCare Africa - one command: real UNHCR data -> Oracle -> synthetic ops data -> charts/forecast -> web app
# Prerequisites: Oracle running, HCA_0 / HCA_2 SQL scripts already run in SQL Developer, venv active.
# Usage (PowerShell, project folder, venv active):   .\RUN_ALL.ps1 -OwnerPw "ChangeMe_Owner_2026"
param([string]$OwnerPw="ChangeMe_Owner_2026",[string]$AppPw="ChangeMe_App_2026",[string]$AskPw="ChangeMe_Ask_2026",
      [string]$Dsn="localhost:1521/xepdb1",[int]$YearFrom=1990,[switch]$SkipDownload,[switch]$NoStart)
$ErrorActionPreference="Stop"
$env:HCA_DSN=$Dsn; $env:HCA_OWNER_PASSWORD=$OwnerPw; $env:HCA_APP_PASSWORD=$AppPw; $env:HCA_ASK_PASSWORD=$AskPw
$env:HCA_ANALYST_PASSWORD="ChangeMe#2026"; $env:FLASK_SECRET=[guid]::NewGuid().ToString("N")
function Step($n,$t){ Write-Host "`n=== [$n] $t ===" -ForegroundColor Cyan }
function Check(){ if($LASTEXITCODE -ne 0){ Write-Host "FAILED - copy the red text above and send it for help." -ForegroundColor Red; exit 1 } }
Step 1 "Database connection test"
python data_processing/run_sql.py "BEGIN NULL; END;"; Check
if(-not $SkipDownload){ Step 2 "Download REAL UNHCR data (from year $YearFrom)"; python data_processing/run_pipeline.py --download --year-from $YearFrom; Check }
Step 3 "Stage + clean in Oracle with PL/SQL (BULK COLLECT / FORALL) + export + cleaning report"; python data_processing/run_pipeline.py --oracle; Check
Step 4 "Synthetic operational data (labelled synthetic)"; python data_processing/run_sql.py "BEGIN pkg_synth.generate(300); END;"; Check
Step 5 "Charts + findings"; python analytics/scripts/analysis.py --source oracle; Check
Step 6 "Forecast: moving average vs linear regression"; python analytics/scripts/forecast.py --source oracle; Check
Step 7 "Technical report PDF"; python documentation/build_report.py; Check
Write-Host "`nALL DONE. Charts: analytics\charts | Findings: analytics\forecasting\findings.md | Report: documentation\reports" -ForegroundColor Green
if(-not $NoStart){ Step 8 "Starting the web app on http://localhost:5000  (Ctrl+C to stop)"; python application/app.py }
