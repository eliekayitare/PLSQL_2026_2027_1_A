# Where is each message, rule and number? (cheat sheet for "change this to that")

## How to change a message in the database (3 steps)
1. Open the file in SQL Developer (File > Open) with the connection **COLDCHAIN_XEPDB1**.
2. Change only the text between the quotes `'...'` on the line given below. Keep the quotes and the `);` at the end.
3. Press **F5**. You must see `... compiled` with no red error table. Then trigger the error again to show the new text.
Line numbers can move by a line or two after an edit: use **Ctrl+F** and search for a few words of the message.

## Error messages from the PL/SQL packages (file : line)
| Code | Message | File : line |
|---|---|---|
| ORA-20001 | Your account is inactive. Contact the admin. | `sql/03_packages/01_pkg_security.sql` : 53 (check_access), 83 (login) |
| ORA-20002 | Role X is not allowed to do this action. | `01_pkg_security.sql` : 57 |
| ORA-20003 | User N does not exist. | `01_pkg_security.sql` : 63 |
| ORA-20004 | Invalid username or password. | `01_pkg_security.sql` : 79 and 89 |
| ORA-20005 | Password must have at least 8 characters. | `01_pkg_security.sql` : 100 |
| ORA-20006 | User N does not exist. (set password) | `01_pkg_security.sql` : 109 |
| ORA-20010 | No unprocessed load run found... / Load run N does not exist | `02_pkg_load.sql` : 144, 154 |
| ORA-20011 | Load run N was already processed. | `02_pkg_load.sql` : 157 |
| ORA-20020 | Unknown produce type... Use MILK, FISH or TOMATOES. | `03_pkg_batch.sql` : 79 and `05_pkg_admin.sql` : 128 |
| ORA-20021 | Quantity must be greater than 0. | `03_pkg_batch.sql` : 83 |
| ORA-20022 | Harvest date cannot be in the future. | `03_pkg_batch.sql` : 87 |
| ORA-20023 | Your account has no district. Contact the admin. | `03_pkg_batch.sql` : 70 |
| ORA-20030 | Batch N does not exist. | `03_pkg_batch.sql` : 133, 230 and `04_pkg_reading.sql` : 60 |
| ORA-20031 | You are not the current custodian of batch N. (**Rule 4**) | `03_pkg_batch.sql` : 138, 248 and `04_pkg_reading.sql` : 65 |
| ORA-20032 | Batch N is already closed. | `03_pkg_batch.sql` : 142, 234 and `04_pkg_reading.sql` : 69 |
| ORA-20033 | Unknown district... | `04_pkg_reading.sql` : 99 |
| ORA-20035 | Reading time cannot be in the future. | `04_pkg_reading.sql` : 77 |
| ORA-20036 | Reading time cannot be before the harvest date. | `04_pkg_reading.sql` : 80 |
| ORA-20038 | Temperature must be a number between -30 and 60 C. | `04_pkg_reading.sql` : 73 |
| ORA-20041 | Batch N is flagged SPOILED. Handover is blocked... (**Rule 5**) | `03_pkg_batch.sql` : 147 |
| ORA-20042 | Batch N is already at the market. It can only be closed... | `03_pkg_batch.sql` : 152 |
| ORA-20043 | Stage skipped: a batch AT_FARM must go to a TRANSPORTER first... (**Rule 3**) | `03_pkg_batch.sql` : 182 |
| ORA-20044 | Wrong receiver: a batch X must be handed to a Y... (**Rule 3**) | `03_pkg_batch.sql` : 186 |
| ORA-20045 | Receiving user N does not exist. | `03_pkg_batch.sql` : 173 |
| ORA-20046 | The receiving user X has an inactive account. | `03_pkg_batch.sql` : 177 |
| ORA-20050 | Outcome must be CLOSED or SPOILED. | `03_pkg_batch.sql` : 219 |
| ORA-20051 | Batch N is flagged SPOILED. Market clearance is blocked... | `03_pkg_batch.sql` : 240 |
| ORA-20052 | Batch N is not flagged SPOILED, so it cannot be closed as SPOILED. | `03_pkg_batch.sql` : 253 |
| ORA-20053 | Batch N has not reached the market yet... | `03_pkg_batch.sql` : 244 |
| ORA-20060 | Username and full name are required. | `05_pkg_admin.sql` : 48 |
| ORA-20061 | Username X is already used. | `05_pkg_admin.sql` : 53 |
| ORA-20062 | Unknown role... | `05_pkg_admin.sql` : 60 |
| ORA-20063 | Unknown district... | `05_pkg_admin.sql` : 70 |
| ORA-20064 | User N does not exist. | `05_pkg_admin.sql` : 106 |
| ORA-20065 | You cannot deactivate your own account. | `05_pkg_admin.sql` : 99 |
| ORA-20066 | Active flag must be Y or N. | `05_pkg_admin.sql` : 95 |
| ORA-20067 | Limit must be a number between -5 and 40 C. | `05_pkg_admin.sql` : 121 |
| ORA-20068 | A farmer needs a district. | `05_pkg_admin.sql` : 73 |
| ORA-20090 | Audit history cannot be changed or deleted. (**Rule 6**) | `sql/04_triggers/03_trg_audit.sql` : 93 |

## Alert messages written by the triggers (the text in the ALERTS table)
- "Temperature X C is above the limit of Y C (+Z)..." (SPOILAGE_RISK): `sql/04_triggers/01_trg_reading_breach.sql` line 21-27
- "Batch N flagged SPOILED: reason." (SPOILED): same file, line 55-57; the reasons ("more than 3 hours above the limit in total", "a single reading was more than 5 C above the limit") are on lines 47-50
- "...below 70 %. Flagged for admin review." (LOW_COMPLIANCE): `sql/04_triggers/02_trg_compliance.sql` line 44-50

## Numbers (rule thresholds)
| What | Value | Where |
|---|---|---|
| Spoil: hours above limit | 3 | `01_trg_reading_breach.sql` line 46 (`v_hours > 3`) and message line 50 |
| Spoil: single reading over limit | 5 C | same file, lines 46-48 |
| Compliance flag | 70 % | `02_trg_compliance.sql` lines 39 and 44-50 |
| Produce limits | Milk 4, Fish 2, Tomatoes 13 | table `produce_types`; website Admin > Temperature limits (or `pkg_admin.set_limit`) |
| Temperature accepted from a sensor | -30 to 60 C | `04_pkg_reading.sql` line 73 |
| Weather outlier range | -5 to 45 C | `02_pkg_load.sql` lines 33-34 (`c_min_temp`, `c_max_temp`) |
| Heat risk HIGH / MEDIUM | 28 C / 25 C | `sql/06_views/02_q3_q5_heat_and_prediction.sql` lines 34-35 (`c_high`, `c_medium`) |
| Q3 heat-day line | 25 C | same file, view `v_q3_district_hour_heat` (`temp_c >= 25`) |
| Moving average / regression window | 7 days / 30 days | same file, lines 76-82 |
| Minimum password length | 8 | `01_pkg_security.sql` line 100 (and `app/app.py` in `admin_create_user`) |

## Website and chatbot text (not in the database)
| What | File |
|---|---|
| Green/red message boxes (the Oracle text is shown as is) | `app/app.py`, function `do()` |
| "must be a number" / "Only an admin can open the admin page" | `app/app.py` (search `flash(`) |
| Login page wording | `app/templates/login.html` |
| Menu names (Batches, Analytics, Assistant, Admin) | `app/templates/base.html` |
| Card titles on the Batches page | `app/templates/batches.html` |
| Chatbot refusal text "I don't have that data." | `python/chatbot.py` line 20 (`NO_DATA`) |
| What the chatbot is told about the data (glossary, rules) | `python/chatbot.py`, `GLOSSARY` |
| LLM model name | `.env`, `LLM_MODEL` |

After editing a website file, stop the site (Ctrl+C in the terminal) and run `python app/app.py` again, then reload the page with Ctrl+F5.
After editing a chatbot file, stop and start the website (or the terminal chatbot) again.
