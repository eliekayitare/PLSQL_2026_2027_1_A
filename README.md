# 💧 Smart Water Infrastructure Fault & Maintenance System (Rwanda WPdx)

**Student Name:** Uwimbabazi Alliance  
**Student ID:** 28756  
**Course:** Advanced Database Systems / Oracle PL/SQL (2026–2027)  
**Branch:** `28756_uwimbabazi_alliance_finalproject`  

---

## 1. Project Overview
The **Smart Water Infrastructure Fault & Maintenance System** is a database-centric Oracle PL/SQL, Streamlit, and Python analytics solution designed to track, prioritize, and resolve rural water facility breakdowns across Rwanda (Rulindo, Gicumbi, Huye, Musanze, and Kicukiro).

Every business rule, security check, priority calculation, workflow state transition, and audit trail is enforced **inside Oracle PL/SQL** rather than relying on frontend code.

---

## 2. How Our Functions, Packages, Triggers, Views & Web App Work Together

Rather than executing raw `INSERT`, `UPDATE`, or `DELETE` queries from Python, the application relies on a tightly coupled PL/SQL pipeline:

```text
[Streamlit Portal / Jupyter AI]
        │
        ├──► Calls PL/SQL Packages (pkg_water_ops / pkg_admin_ops / app_login_user)
        │         │
        │         ├──► 1. pkg_security.check_access()  ──► Blocks INACTIVE users (ORA-20001) & wrong roles (ORA-20002)
        │         ├──► 2. pkg_rules.calc_priority()      ──► Computes severity + population + age urgency score
        │         └──► 3. DML on Core Tables (FAULT_REPORTS, MAINTENANCE_TASKS, REPAIR_RECORDS)
        │                   │
        │                   └──► 4. Automated Database Triggers Fire Automatically:
        │                         • trg_urgent_fault_alert     ──► Creates FAULT_ALERTS if priority >= 80
        │                         • trg_facility_fault_status  ──► Degrades WATER_FACILITIES to NON_FUNCTIONAL/PARTIAL
        │                         • trg_tech_set_busy          ──► Locks TECHNICIANS.availability to BUSY
        │                         • trg_repair_auto_close      ──► Closes task, resolves report, restores facility & frees tech
        │                         • trg_audit_*_upd_del        ──► Writes row-level changes to AUDIT_LOG
        │
        └──► Read-Only AI User (c##ai_reader) ──► Queries V_AI_FAULT_SUMMARY, V_AI_PREDICTIONS, V_AI_AUDIT_SUMMARY
```

### Component Interaction Breakdown
1. **Functions & Rule Constants (`pkg_rules`):**
   * `pkg_rules.c_urgent_threshold` (`80`) and the `pkg_rules.calc_priority(severity, population, install_year)` function calculate an objective urgency score so breakdowns affecting larger communities on aging water points automatically rise to the top.
2. **Security Gatekeeper (`pkg_security` & `app_login_user`):**
   * Every operational procedure calls `pkg_security.check_access(p_user_id, p_required_role, v_actor)` first. It verifies that the account exists, confirms `status = 'ACTIVE'`, and ensures role separation (e.g., preventing a Community Member from dispatching technicians).
3. **Bulk ETL & Quarantine (`pkg_load`):**
   * Uses `BULK COLLECT` to load staged Rwanda WPdx data from `STG_WPDX_RAW` into `WATER_FACILITIES` while isolating malformed or incomplete records in `LOAD_REJECTS`.
4. **Operational & Admin Packages (`pkg_water_ops` & `pkg_admin_ops`):**
   * `pkg_water_ops` handles the core citizen-to-technician lifecycle (`submit_fault`, `assign_technician`, `complete_repair`).
   * `pkg_admin_ops` handles citizen self-registration (`register_citizen`), technician fault verification (`verify_fault`), officer priority overrides (`update_priority`), and full cascade Admin CRUD (`admin_create/update/delete_user` & `facility`).
5. **Automated Triggers (`TRG_*`):**
   * Triggers guarantee state consistency across tables without extra application code: inserting a fault degrades facility status and raises urgent alerts; assigning a task locks the technician as `BUSY`; inserting a repair record automatically resolves the fault, restores the facility to `FUNCTIONAL`, and frees the technician.
6. **Least-Privilege AI Views (`c##ai_reader`):**
   * The embedded AI assistant connects strictly as `c##ai_reader`, which has zero access to base tables and can only `SELECT` from `v_ai_fault_summary`, `v_ai_predictions`, and `v_ai_audit_summary`.

---

## 3. Challenges Faced & How They Were Solved

| Challenge Faced | Root Cause | Solution Implemented |
| :--- | :--- | :--- |
| **1. `ORA-32795: cannot insert into a generated always identity column`** | Attempting to manually supply primary key IDs (`user_id`, `tech_id`) during seed/test inserts on `GENERATED ALWAYS AS IDENTITY` columns. | Removed explicit IDs from `INSERT` statements and used `RETURNING  INTO` inside PL/SQL blocks to capture generated IDs dynamically. |
| **2. `ORA-02292: integrity constraint violated - child record found` during Admin Delete** | Deleting a user or technician who had already submitted reports or been assigned maintenance tasks violated foreign keys (`FK_REP_USER`, `FK_TASK_TECH`). | Upgraded `pkg_admin_ops.admin_delete_user` and `admin_delete_facility` to cleanly cascade-delete dependent child records (`FAULT_ALERTS`, `REPAIR_RECORDS`, `MAINTENANCE_TASKS`, `FAULT_REPORTS`, `TECHNICIANS`) before removing the parent record. |
| **3. `ORA-04091` / Trigger Invalidation (`TRG_URGENT_FAULT_ALERT`)** | Recompiling `pkg_rules` invalidated dependent triggers referencing `pkg_rules.c_urgent_threshold`. | Recompiled dependent triggers (`ALTER TRIGGER trg_urgent_fault_alert COMPILE`) and added a `USER_OBJECTS` validation check to verify all objects remain `VALID`. |
| **4. Protecting Sensitive User Data from the AI Assistant** | Allowing an AI query layer direct access to `APP_USERS` or `AUDIT_LOG` risked exposing internal credentials or unauthorized data. | Created a restricted Oracle user (`c##ai_reader`) granted `SELECT` exclusively on three pre-aggregated summary views (`v_ai_*`), blocking all direct table access and DML. |

---

## 4. Lessons Learned
* **Database-First Integrity Beats Frontend Validation:** Enforcing rules (`ORA-20001` through `ORA-20020`) and triggers inside Oracle PL/SQL guarantees that data remains consistent whether accessed via Streamlit, Jupyter Notebook, or SQL Developer.
* **Set-Based & Bulk Processing Matters:** Using `BULK COLLECT` in `pkg_load` drastically reduces context switches between PL/SQL and the SQL engine when ingesting thousands of WPdx rows.
* **Separation of Duties & Least Privilege:** Isolating `c##ai_reader` to read-only summary views and gating every package procedure with `pkg_security.check_access` provides strong defense-in-depth.
* **Iterative Modular Design:** Splitting the frontend into `app.py`, `role_views.py`, `admin_views.py`, and `ai_helper.py` alongside numbered SQL scripts (`01`–`05`) made debugging, testing, and version control clean and maintainable.

---

## 5. How to Run the System
1. **Oracle Database (`water_system`):** Run `01_schema_tables.sql` → `02_packages.sql` → `03_triggers_views.sql` → `04_seed_data.sql` → `05_live_demo.sql`.
2. **Web Portal:**
   ```powershell
   cd C:\Users\Administrator\Documents\final_project\PLSQL_2026_2027_1_A
   ..\.venv\Scripts\Activate.ps1
   streamlit run app.py --theme.primaryColor="#1f77b4"
   ```
3. **Analytics Notebook:** Open `analysis.ipynb` in VS Code and run all cells.
