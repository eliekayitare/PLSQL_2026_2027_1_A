# AUCA Registrar Module — Assignment 6

**Course:** INSY 8311 — Database Development with PL/SQL  
**Name:** David Iyera  
**ID:** 28055  

## 1. Project Overview

Assignment 6 adds PL/SQL triggers to the registrar module. Rather than relying on procedures to enforce business rules, the triggers enforce them automatically at the database level — any path that touches the data (direct SQL, a procedure, a tool, or a future API) will go through the same rules without extra code.

## 2. Module Organization

| Phase | File | Main Work |
|---|---|---|
| 1 | `01_setup_and_baseline.sql` | Create `ENROLLMENT_AUDIT` table and sequence; baseline queries. |
| 2 | `02_trg_support_pkg.sql` | Error-code constants, `raise_error`, maintenance mode flag. |
| 3 | `03_validation_triggers.sql` | BEFORE row triggers: student validation, enrollment pre-checks, score enforcement, course protection. |
| 4 | `04_audit_cascade_triggers.sql` | AFTER triggers: enrollment audit trail, student status cascade, statement-level capacity guard, maintenance lock. |
| 5 | `05_report_pkg_audit.sql` | Extended reporting: audit trail, score-change history, enrollment status summary. |
| 6 | `06_go_live_test.sql` | Integration test for all triggers; rolls back at the end. |
| 7 | `07_trigger_management.sql` | Enable/disable triggers; validity and error check. |

## 3. Design Decisions

### Why some triggers are statement-level and others are row-level

`trg_enrollments_audit` and `trg_students_status_cascade` are row-level triggers because they need access to `:OLD` and `:NEW` values. `trg_enrollments_capacity` is a statement-level AFTER trigger. I could not make it row-level because the trigger body queries `ENROLLMENTS` to check total active count — querying the table that is currently being modified from a row-level trigger causes a mutating-table error (ORA-04091). A statement-level trigger fires once after all rows are processed, so by that point the table is stable and can be queried safely.

`trg_enrollments_maintenance` is also statement-level because I want to block the entire DML statement before any row-level work begins. A row-level BEFORE trigger would still fire once for the first row even though the intent is to stop everything.

### Centralising error codes in `trg_support_pkg`

All triggers call `trg_support_pkg.raise_error` instead of calling `RAISE_APPLICATION_ERROR` directly. This means every error message is defined once and the `-20xxx` codes are named constants rather than magic numbers. If the wording of a message changes, I update one line in the package rather than hunting through every trigger.

### Why `trg_students_status_cascade` uses a WHEN clause

The WHEN clause (`WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')`) limits the trigger to only the cases where a student is being deactivated. Without it, the trigger body would fire on every status update, including updates that change nothing about enrollment eligibility. The WHEN clause is evaluated before the trigger body executes and costs virtually nothing.

### Score rounding and grade derivation in a trigger

Moving score rounding and grade derivation into `trg_enrollments_score` means these rules apply to any UPDATE on the score column — through a procedure, a direct UPDATE, or a bulk load. In Assignment 4, the rounding and grade were only enforced when going through `pr_record_score`. The trigger closes that gap.

## 4. Challenges and Lessons Learned

**Mutating-table error:** My first version of the capacity check was a row-level AFTER trigger that counted active enrollments after each insert. It raised ORA-04091 (table is mutating) immediately. Moving the count to a statement-level AFTER trigger solved this — the statement-level version queries the table after every row for the statement has been processed, so the table is no longer in a mid-DML state.

**WHEN clause scoping:** I initially wrote the WHEN clause with `:OLD.status` and `:NEW.status` but the colon prefix is only for the trigger body, not the WHEN clause. The correct form is `OLD.status` and `NEW.status` without colons in the WHEN clause. Oracle gives a confusing compile error without that; reading the documentation for WHEN clause syntax made this clear.

**Maintenance mode and package state:** `trg_support_pkg.set_maintenance_mode(TRUE)` sets a package-level boolean variable. I learned that this state persists for the life of the database session, not just the current transaction. Rolling back does not reset it. In the go-live test I had to explicitly call `set_maintenance_mode(FALSE)` after the maintenance test block, otherwise all subsequent enrollment attempts in the same test session would also be blocked.

**Trigger firing order:** Oracle fires BEFORE statement triggers first, then BEFORE row triggers, then AFTER row triggers, then AFTER statement triggers. Knowing this order was important when I debugged the go-live test: `trg_enrollments_maintenance` (BEFORE statement) fires before `trg_enrollments_before_insert` (BEFORE row), so maintenance mode correctly blocks everything before any row-level validation runs.
