# Where each business rule lives (for live-modification questions)

| # | Rule | Enforced in (primary) | Backstop | Error | How to change it live |
|---|---|---|---|---|---|
| 1 | Only authenticated, active users act | `pkg_security.authenticate`, `resume_session`, `require_auth` (database/packages/02_pkg_security.sql) | guard triggers call `require_permission` -> `require_auth` | ORA-20001 / ORA-20002 | Edit `require_auth` / the `status <> 'ACTIVE'` checks; lock threshold = `system_settings.MAX_FAILED_LOGINS` |
| 2 | Role + organisation/country validation | `pkg_security.require_permission`, `require_scope`, `in_scope_location`; permission matrix in `role_permissions` (tables/02_seed_reference_data.sql) | `trg_guard_*` (triggers/02), views filter by `in_scope_location` | ORA-20003 / ORA-20004 | Change a role's rights with `INSERT/DELETE ON role_permissions` (no code change) |
| 3 | Org + valid location + APPROVED programme | `pkg_assist.validate_context` | FK constraints; `ck_prog_status` | ORA-20008 | Edit status test in `validate_context` |
| 4 | Positive quantity + defined unit | `pkg_assist.record_distribution` (and `record_activity` for participants) | `ck_dist_qty CHECK (quantity > 0)`, FK to `measurement_units` | ORA-20006 / ORA-02290 | Edit the `p_quantity <= 0` test or add a unit row |
| 5 | Duplicate assistance blocked unless documented exception | Trigger 2 `trg_dist_duplicate` + `pkg_assist.is_duplicate_committed`; same-transaction duplicates by unique index `uq_dist_no_duplicate` (indexes/01) | `ck_dist_exc_reason` | ORA-20005 | Duplicate key = beneficiary + category + programme + period: change `period_code` granularity or index/trigger columns |
| 6 | Sensitive data protected; analysis on de-identified views | `v_med_*` gated by `can_read_medical`; `v_social_*` by `can_read_social`; `v_an_*` by `can_read_analytics` (views/01_views.sql); audit log never stores `clinical_note`; Ask account has SELECT on `v_an_*` only (security/02) | Social Worker has no `HEALTH_READ`; Analyst has no `SOCIAL_READ`/`HEALTH_READ` | zero rows / ORA-20003 | Add/remove permission rows; edit view WHERE clause |
| 7 | Referral closure needs outcome + closing date | `pkg_assist.close_referral`, trigger `trg_ref_closure` | `ck_ref_closure` CHECK | ORA-20007 | Edit trigger/procedure/constraint |
| 8 | Invalid imported rows -> rejected table with reason | `pkg_data_clean.run_cleaning` (+ `validate_row`) -> `rejected_records` | `SAVE EXCEPTIONS` handler writes `LOAD_ERROR` rows | n/a | Add a check in `validate_row`; reason codes listed in DATA_SOURCES.md |

Custom exceptions (`pkg_exceptions`): e_not_authenticated -20001, e_inactive_account -20002, e_permission_denied -20003, e_out_of_scope -20004,
e_duplicate_assist -20005, e_invalid_quantity -20006, e_invalid_closure -20007, e_invalid_context -20008, e_invalid_data -20009, e_sensitive_data -20010.

## Required PL/SQL components -> location
| Component | Location |
|---|---|
| Stored procedures | `pkg_assist.*`, `procedures/01_procedures.sql` (sp_print_audit_trail, sp_unmet_needs_report, sp_mark_alerts_read) |
| Functions | `functions/01_functions.sql`; `pkg_reports.completion_rate`; `pkg_security.in_scope_location`, `perm_flag` |
| Explicit cursor (OPEN/FETCH/CLOSE) | `pkg_reports.completion_by_category` |
| Parameterised cursors | `pkg_reports.regional_summary` (`c_region(p_cid)`), `sp_print_audit_trail` (`c_aud`) |
| Cursor FOR loops | `pkg_reports.regional_summary`, `pkg_data_clean.print_report`, `pkg_synth.generate` |
| Packages | `pkg_exceptions, pkg_security, pkg_audit, pkg_assist, pkg_reports, pkg_data_clean, pkg_session, pkg_synth` |
| Triggers (16) | `triggers/01..06` |
| Custom exceptions | `pkg_exceptions` |
| BULK COLLECT | `pkg_data_clean.run_cleaning` (`FETCH ... BULK COLLECT LIMIT`), `pkg_reports.top_host_countries`, `sp_unmet_needs_report`, `pkg_synth` |
| FORALL | `pkg_data_clean.run_cleaning` (MERGE countries, INSERT production with SAVE EXCEPTIONS, INSERT rejects, UPDATE status) |
| DBMS_OUTPUT | `pkg_reports`, `pkg_data_clean.print_report`, `sp_*` |
