# ColdChain Watch - demo script (14 steps)

Target: about 12-15 minutes. Practise it twice before recording. Passwords: `Cold#2026` for every test user.

## Before you press record
1. Oracle XE is running; SQL Developer has COLDCHAIN_XEPDB1 open (and SYSTEM_XEPDB1 if you need it).
2. Terminal 1: `cd coldchain-watch`, `.venv\Scripts\activate`, `python app/app.py` (leave it running).
3. Chrome open on `127.0.0.1:5000`, logged out.
4. Register one fresh MILK batch as `farmer_jean` so you have a clean batch to use (note its number: <ID>).
5. Say clearly in the video: the batches are **simulated test data built on real Open-Meteo temperatures**.

| # | Step | What you show | What you say (key point) |
|---|------|---------------|--------------------------|
| 1 | Intro | Title, name, ID 29185, group A | Problem: produce (milk, fish, tomatoes) spoils when a cold chain breaks; goal: trace every batch and flag risk early. 4 roles, 7 rules, 5 questions. |
| 2 | Git | GitHub branch `29185_Irakoze_Nicole_Promesse_finalproject`, commit history | One branch, one commit per phase (setup, schema, load, rules, triggers, test data, analytics, chatbot, website). |
| 3 | ER + tables | `docs/er_diagram.png`, then SQL Developer table list (16 tables) | Reference tables, batch chain (batches, batch_custody, temp_readings, alerts), weather tables (staging, rejects, clean), audit_log. |
| 4 | Constraints | Run `sql/09_demo/02_constraint_proof.sql` | Six deliberate mistakes, six refusals: unique, check, foreign key, not null. |
| 5 | Load report | `SELECT * FROM load_runs;` and `SELECT reason, COUNT(*) FROM weather_rejects GROUP BY reason;` (or the dirty-row test run 2: 7 of 7 rejected) | Raw text goes to staging, PL/SQL cleans with BULK COLLECT + FORALL, bad rows are kept with a reason, never silently dropped. |
| 6 | Break each rule | SQL Developer, F5 (replace <ID>): see the block below | Rules live in PL/SQL packages, not in the website. |
| 7 | Inactive user and role | Website: log in as `farmer_samuel` (inactive) then `transporter_paul`; Admin: deactivate then reactivate `farmer_jean` | Rule 1: inactive accounts are blocked everywhere; role decides what each user can do. |
| 8 | The 4 triggers | Website: as `transporter_paul` log 6.5 C on the milk batch, open batch trace | Triggers: breach/alert, spoil lockout, compliance score, audit. Show the red row and the alert. |
| 9 | Audit history | Website Admin > Audit history; then `DELETE FROM audit_log;` in SQL Developer | Rule 6: every change recorded with who/when/before/after; history cannot be changed (ORA-20090). |
| 10 | Answers + charts + findings | Website > Analytics | Read the 3 key findings aloud (Fish most vulnerable, Transit most severe stage, Nyagatare hottest hours / aline flagged). |
| 11 | Prediction | Analytics Q5 + transport advice | Moving average vs linear regression, tested on the last 90 days; the method with the lower error is used per district. Prediction is for 1 Jan 2026 (the day after the last data). |
| 12 | AI chatbot | Website > Assistant: ask 2 answerable questions, then `What is the price of tomatoes in Kigali market?` | Connected to the database through the read-only user AI_READER (SELECT on v_ai_* views only); it answers "I don't have that data" when the data is not there. Optional: `python python/chatbot.py` shows the SQL it wrote. |
| 13 | Website | Walk one batch: register, hand over, log, hand over, close | Every button calls a PL/SQL procedure; rule errors show on the page. |
| 14 | Live rule change | See "Live rule change drill" below | Change one rule, recompile, show the new behaviour, explain each line you touched. |

## Step 6: break each rule (SQL Developer, COLDCHAIN_XEPDB1, F5)
User ids: 1 admin, 2 farmer_jean, 3 farmer_marie, 4 transporter_paul, 5 transporter_aline, 6 market_eric, 7 market_grace, 8 farmer_samuel (inactive).
```sql
SET SERVEROUTPUT ON
-- Rule 1: inactive user
EXEC pkg_batch.register_batch(8, 'MILK', 10);
-- Rule 1: wrong role (a transporter cannot register a batch)
EXEC pkg_batch.register_batch(4, 'MILK', 10);
-- Rule 2: limit must be sensible
EXEC pkg_admin.set_limit(1, 'MILK', 50);
-- Rule 3: custody must follow the chain (farmer cannot give straight to a market agent)
EXEC pkg_batch.handover(2, <ID>, 6);
-- Rule 4: only the current custodian can act (aline does not hold the batch)
EXEC pkg_reading.log_temperature(5, <ID>, 3);
-- Rule 5: a reading more than 5 C over the limit spoils the batch...
EXEC pkg_reading.log_temperature(2, <ID>, 12);
-- ...and then it can no longer move:
EXEC pkg_batch.handover(2, <ID>, 4);
-- Rule 6: history is immutable
DELETE FROM audit_log;
-- Rule 7: show the flagged handler
SELECT username, score_pct, needs_review FROM v_q4_handler_compliance ORDER BY score_pct;
```
Each error line is the evidence. Say which rule each one proves.

## Step 14: live rule change drill (practise ONE of these until you can explain every line)
| Change | File | Edit | Then |
|---|---|---|---|
| Spoil after 2 hours instead of 3 | `sql/04_triggers/01_trg_reading_breach.sql` | line 46 `v_hours > 3` to `> 2`, and the message text on line 50 | F5, log readings on a new batch, show it spoils one reading earlier |
| Flag below 80% instead of 70% | `sql/04_triggers/02_trg_compliance.sql` | the number 70 on lines 39 and 44-50 | F5, then `SELECT * FROM v_q4_handler_compliance` (transporter_paul 89 stays ok, raise to 90 to flag him) |
| Milk limit 4 C to 3 C (no code) | Website > Admin > Temperature limits | new limit 3 | Log 3.5 C on a milk batch: it is now a breach |
| Heat risk HIGH from 28 C to 26 C | `sql/06_views/02_q3_q5_heat_and_prediction.sql` | `c_high` on line 34 | F5, Admin > Run predictions, Analytics shows the new risk level |

After the drill, undo the change (or run the reset scripts) so the database is back to normal.

## Live weather re-load (if the instructor asks to see the load again)
1. `sql/09_demo/01_reset_weather.sql` (F5): weather tables empty.
2. Terminal: `python python/load_staging.py` (about 1 minute).
3. Website > Admin > Clean & load newest run, then Run predictions.
