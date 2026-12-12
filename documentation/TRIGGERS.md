# Trigger documentation

| # | Trigger(s) | Table | Event / timing | Behaviour | Expected result | Error handling | Test |
|---|---|---|---|---|---|---|---|
| 1 | `trg_aud_*` (8, generated) | users_account, programmes, beneficiaries, health_needs, medical_referrals, assistance_requests, assistance_distributions, humanitarian_activities | AFTER INSERT/UPDATE/DELETE, row | `pkg_audit.log_event` inserts table, operation, key, app user, DB user, timestamp, old/new values (no sensitive columns) | one `audit_log` row per changed row, rolled back with the transaction | none swallowed: if logging fails the DML fails | T-12 |
| 2 | `trg_dist_duplicate` | assistance_distributions | BEFORE INSERT, row | non-exception: autonomous read for committed duplicate -> raise; exception row: needs `DUPLICATE_EXCEPTION` + reason >= 10 chars | duplicate blocked; documented exception stored | ORA-20005; same-transaction duplicate -> ORA-00001 mapped to ORA-20005 by `record_distribution` | T-09, T-10 |
| 3 | `trg_dist_update_request` | assistance_distributions | AFTER INSERT, row, WHEN request_id NOT NULL | sets linked request to ADDRESSED + `addressed_date` | status moves PENDING/IN_PROGRESS -> ADDRESSED | UPDATE only when still open; no error path needed | T-08 |
| 4 | `trg_req_unmet_alert` | assistance_requests | AFTER INSERT, statement | `pkg_assist.refresh_unmet_alerts`: one unread alert per region whose PENDING+IN_PROGRESS count exceeds `UNMET_THRESHOLD` | row in `notifications` for the regional coordinator | no duplicate unread alert per region | T-13 |
| + | `trg_guard_health_needs`, `trg_guard_referrals` | health_needs, medical_referrals | BEFORE INSERT/UPDATE/DELETE, statement | require `HEALTH_WRITE` | non-medical roles blocked even via direct SQL | ORA-20001/2/3 | T-04b |
| + | `trg_guard_requests`, `trg_guard_distributions` | assistance_requests, assistance_distributions | same | require `SOCIAL_WRITE` | medical officers blocked | ORA-20003 | T-04 |
| + | `trg_ref_closure` | medical_referrals | BEFORE INSERT/UPDATE, row | CLOSED needs outcome + closing date | friendly error before CHECK | ORA-20007 | T-11 |

Design notes: (a) the duplicate check uses an AUTONOMOUS_TRANSACTION read to avoid the mutating-table error ORA-04091; the function-based unique index closes the remaining gap for duplicates inside one transaction. (b) The unmet-alert logic lives in a package procedure so the synthetic generator can disable the trigger during bulk loading and call it once.
