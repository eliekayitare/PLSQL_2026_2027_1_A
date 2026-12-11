# Demo guide

## Setup, once
1. Back up your database. Create folder C:\car_data.
2. Tables, data, procedures and triggers from Phases V to VII must already exist. The sequence status_history_seq (in QUERIES) must exist too.
3. Download the data (DATA_SOURCE.md), unzip, run `python data/prepare_data.py FLAT_CMPL.txt`, copy complaints.txt to C:\car_data.
4. In SQL Developer, connected as shumbusho to your PDB, run sql/08_upgrade.sql (F5). Read the output for errors.
5. `pip install oracledb flask matplotlib`
6. Run sql/09_demo.sql one statement at a time. The errors in steps 6 to 8 are intended.

## Steps
| Step | Do | Say |
|---|---|---|
| 1 Introduction | none | "Dealerships lose track of inspections and faults when records are scattered. My Oracle and PL/SQL system keeps them in one place, enforces rules, records who did what and predicts which parts to check." |
| 2 Git | git branch; git log --oneline | "This is my branch and my progress." |
| 3 Design | ERD plus the new tables below | "Primary keys identify rows; foreign keys link them." |
| 4 Prove it | constraint query | "These constraints exist in Oracle." |
| 5 Load | load_data | "BULK COLLECT reads 1000 rows at a time; FORALL inserts them; bad rows go to load_rejects with a reason." |
| 6 Break a rule | register_car | "R1 no future year, R2 no duplicate ID, plus the weekday rule." |
| 7 Roles | inactive user, wrong role | "check_access runs before every action." |
| 8 Triggers | record_fault three times | "The car goes to IN_REPAIR and the third fault raises an alert." |
| 9 History | audit_log, status_history | "Who, what and when, including blocked attempts." |
| 10 Findings | python analysis.py | Read the three printed findings. |
| 11 Prediction | v_ai_predictions, inspect | "I compare a 3-month average with a linear regression. inspect() uses the average to list parts to check." |
| 12 Ask | website: "Common faults for Toyota?", then "Who will win the league?" | "It connects as ai_reader, which can only read two views. It matches keywords." |
| 13 Use it | python app/app.py | "The website calls my PL/SQL, so the same rules apply." |
| 14 Live change | c_repeat_limit 3 to 2 | "The rule is one constant. I recompile and show the new behaviour." |

New tables: roles, role_permissions, app_users, fault_alerts, fault_predictions, load_rejects, stg_complaints (external).
Relations: roles to app_users and role_permissions; mechanic to app_users; car to fault_alerts.

## Differences to fix in your documents before presenting
- Data dictionary (Phase III) lists LOW/MEDIUM/HIGH, REPAIR, PENDING and some column names that the real tables do not have. Make it match Phase V.
- The BPMN and README promise automatic flagging of repeated faults. It is added now (trg_fault_repeat).
- Turning c_weekday_rule off is only for demonstrating on a weekday; tell your instructor.
- README files show real passwords, and shumbusho has DBA and SYSDBA. Change passwords before publishing.
