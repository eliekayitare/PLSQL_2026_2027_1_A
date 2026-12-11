# Kliniki360 website and AI

The website (Streamlit) only collects input, calls the Kliniki360 PL/SQL packages and shows the
result. All business rules and role checks are in the database: when Oracle refuses an action, the
page shows Oracle's message and error code.

It connects as `KLINIKI_WEB`, which can only execute the packages and read the public views.

## Requirements

* Python 3.9 or newer, packages in `requirements.txt` (`python-oracledb` in thin mode, no Oracle client needed)
* Oracle database with scripts `00`–`13` applied
* Ollama with the model `llama3.2:3b` for the AI page

## Start

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
streamlit run app.py
```

Connection settings can be changed with the environment variables `KLINIKI_DB_USER`,
`KLINIKI_DB_PASSWORD`, `KLINIKI_DB_DSN` (default `localhost:1521/XEPDB1`), `OLLAMA_URL` and
`OLLAMA_MODEL`.

Run `streamlit run app.py` from this folder so that `.streamlit/config.toml` (colours and theme) is used.

## Pages

| Page | Who | PL/SQL called |
|---|---|---|
| Home | everyone | public views `v_country_summary`, `v_q3_regions_without_hospital`, `v_density_forecast` |
| Find a facility | everyone | `kl_app.find_near_place`, `find_nearest`, `search_facilities` |
| Facility details | everyone | `kl_app.facility_details` |
| Report a problem | everyone | `kl_app.report_problem` |
| USSD phone | everyone | `kl_ussd.reply` |
| Insights (charts, forecast, findings) | everyone | public views `v_country_summary`, `v_q3`…`v_q8`, `v_density_forecast` |
| Ask Kliniki360 (full page and the 💬 button on every page) | everyone | `ask_kliniki.py` as `KLINIKI_AI` (views only) |
| Staff login | staff | `kl_security.login`, `kl_web.whoami` |
| Dashboard | manager, officer, admin | `kl_web.workload`, `kl_app.list_alerts`, `kl_app.facility_details`, `kl_web.my_requests` |
| My facility / Manage a facility | manager, officer, admin | `set_status`, `confirm_service`, `remove_service`, `request_update`, `request_closure`, `kl_web.facility_history`, `kl_web.my_requests` |
| Propose a facility | manager, officer, admin | `kl_app.request_new_facility` |
| Approvals | officer, admin | `list_pending_requests`, `approve_request`, `reject_request` |
| Citizen reports | officer, admin | `list_open_reports`, `resolve_report` |
| Alerts | officer, admin | `list_alerts`, `acknowledge_alert`, `kl_web.workload` |
| My profile (details and password change) | manager, officer, admin | `kl_web.my_profile`, `kl_security.change_password` |
| Administration | admin | `kl_security.create_user`, `set_user_active`, `reset_password`, `unlock_user`, `kl_app.add_facility_type`, `kl_forecast.run_forecast`, `kl_web.list_users`, `load_report`, `load_rejects`, `recent_audit` |

## Ask Kliniki360 (requirement 9)

* Reads only views: `KLINIKI_AI` has SELECT on the views granted in `10_views.sql`,
  `15_population_forecast.sql` and `16_findings.sql`, and nothing else. The code also rejects any query
  that names something other than those views.
* Never changes data: requests to change data are refused before anything runs, including
  "it is just for practice". Only one SELECT is accepted, inside a READ ONLY transaction.
* Never invents: the answer is written only from the rows the database returned. With no rows, the
  answer is a fixed "not in the data" message and the model is not asked. The page shows the SQL and
  the rows used for every answer.

## Examples of rules enforced in the database

| Action on the website | Result |
|---|---|
| Manager sets TEMP_CLOSED without a reason | ORA-20019 |
| Health officer of Zimbabwe approves a Rwandan request | ORA-20005 |
| Login as an inactive account | ORA-20003 |
| New facility with the same name and type within 100 m | ORA-20012 |
| Latitude outside sub-Saharan Africa | ORA-20011 |
