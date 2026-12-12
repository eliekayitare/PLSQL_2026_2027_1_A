# IVACMS – Short Report (convert to PDF)
1. **Problem** – paper visitor registers in hotels, compounds, prisons: no live "who is inside", unauthorized access, lost records. Users: receptionist, approver, guard, admin, visitor.
2. **Design** – tables: ROLES, LOCATIONS, ACCESS_POINTS, APP_USERS, VISITORS, HOSTS, VISITS, ACCESS_LOGS, DENIED_ATTEMPTS, AUDIT_LOG, ALERTS, VISIT_FORECAST, ASK_LOG + loading tables. Add your ERD screenshot.
3. **Data cleaning** – source link, row count, problems found, decision for each, `LOAD_REPORT` numbers, reject breakdown query result.
4. **Business rules & roles** – table of 10 rules → where enforced → error code.
5. **Results** – charts (status, peak hours, daily visits) + **3 findings from YOUR data** (run `top_visitors`, `peak_hours`, `status_summary`, `denied_attempts` and write what they show).
6. **Prediction** – daily visits per location, moving average vs linear trend, MAE back-test on last 14 days, best method, use: FORECAST_HIGH alert at 80% of capacity.
7. **Ask the system** – views-only access, Ollama `llama3.2`, example Q&A screenshots.
8. **Conclusion & limits** – synthetic parts of data, text charts only.
