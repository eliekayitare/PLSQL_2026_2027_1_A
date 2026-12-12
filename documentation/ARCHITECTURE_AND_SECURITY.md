# System architecture, security and Ask Your System

```
 Browser --HTTPS--> Flask (application/app.py) --python-oracledb--> Oracle (schema HCA_OWNER)
                       |  account HCA_APP: EXECUTE pkg_session, pkg_assist, pkg_reports; SELECT role-gated views
                       |  (no table privileges, cannot call pkg_security.begin_system_job)
                       +--> Ask Your System (application/ask_system.py) --account HCA_ASK_RO--> 8 approved v_an_* views (SELECT only)
 Python analytics (analytics/scripts) --HCA_APP + analyst login--> v_an_* views --> charts, forecasts
 Data pipeline (data_processing) --HCA_OWNER--> staging -> pkg_data_clean (PL/SQL) -> production / rejected_records
```
**Rules live in the database.** The web app is a thin client: it forwards the session token (`pkg_session.resume`), calls packages and displays ORA-200xx messages. Bypassing the UI (SQL Developer, direct DML) still hits the guard triggers, CHECK constraints, and gated views.

**Authentication.** Salted SHA-256 (`STANDARD_HASH`) with random salt (`DBMS_CRYPTO.RANDOMBYTES`); failed-login counter locks the account after `MAX_FAILED_LOGINS` (autonomous transaction so the count persists); sessions are random 256-bit tokens with expiry in `user_sessions`. For production use a stronger KDF (e.g. PBKDF2/argon2 in the app tier) or external IdP — documented limitation.

**Sensitive data.** Beneficiaries are pseudonymous codes (no names/contacts stored). `clinical_note` is visible only through `v_med_*` (HEALTH_READ) and never in audit logs. Analysts and the AI see aggregate views with no beneficiary identifiers.

**Ask Your System (read-only) - five layers:** (1) DB account with SELECT on 8 views only; (2) user authenticated first, views return no rows for unauthorised roles/regions; (3) only pre-written SELECT templates run, free text only chooses an intent (keyword scoring or optional local Ollama model restricted to returning an intent label) and a country bound as a parameter; (4) `assert_read_only` re-validates every statement (single SELECT, approved views, no DML/DDL/comments); (5) answers are composed by code from returned rows, and empty results produce "unavailable". Tests: `ReadOnlyAI` class (7 tests covering 9 blocked statements, executed) + T-16.

**Known limitations.** Demo passwords must be changed; TLS termination is deployment-specific; package state is per session (the app re-establishes it from the token on every request); single-node prototype; no row-level encryption.
