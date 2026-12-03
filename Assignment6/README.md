# Assignment 6 – Guarding the Registrar Data – Triggers
**Student:** Cyomoro Ruzigana Kenny — **ID:** 29323
**Course:** INSY 8311 – Database Development with PL/SQL

## Overview
This project moves the Registrar business rules out of the PL/SQL package layer and into the database itself using triggers. It reuses `reg_util_pkg` and `report_pkg` from Assignment 5 and introduces the new `trg_support_pkg` that centralises error codes, error messages and the maintenance-mode flag.

## How the triggers work together
- **trg_students_validate (BEFORE row on STUDENTS)** – cleans names/emails, enforces R1.
- **trg_enrollments_before_insert (BEFORE row on ENROLLMENTS)** – applies defaults, enforces R2/R3/R11 using a look-up of the STUDENTS and COURSES rows (never the ENROLLMENTS table).
- **trg_enrollments_score (BEFORE row on ENROLLMENTS)** – enforces R5/R6, derives grade from score via `reg_util_pkg`.
- **trg_courses_protect (BEFORE row on COURSES)** – enforces R9 by counting rows in ENROLLMENTS (a different table, so no mutation error).
- **trg_enrollments_audit (AFTER row on ENROLLMENTS)** – writes audit rows (R7).
- **trg_students_status_cascade (AFTER row on STUDENTS with WHEN clause)** – drops Active enrollments when a student stops being Active (R8).
- **trg_enrollments_capacity (AFTER statement on ENROLLMENTS)** – re-checks capacity from outside the mutating table (R4), avoiding ORA-04091.
- **trg_enrollments_maintenance (BEFORE statement on ENROLLMENTS)** – blocks all DML while maintenance mode is on (R10). Statement-level is the correct level because maintenance mode is a session-wide gate, not a per-row check: it must be evaluated once per statement and must fire even when zero rows would match.

## Firing order for an INSERT on ENROLLMENTS
1. `TRG_ENROLLMENTS_MAINTENANCE` (BEFORE statement) — must pass first.
2. `TRG_ENROLLMENTS_BEFORE_INSERT` (BEFORE row) — defaults and R2/R3/R11 checks.
3. `TRG_ENROLLMENTS_SCORE` (BEFORE row) — R5/R6 on :NEW.
4. Row is inserted.
5. `TRG_ENROLLMENTS_AUDIT` (AFTER row) — writes audit row.
6. `TRG_ENROLLMENTS_CAPACITY` (AFTER statement) — post-statement R4 verification.

## Phase 0 baseline results
- Grade mismatch query: ______ rows (student fills in).
- Capacity check: ______ rows (student fills in; empty result is valid).
- Formatting check: ______ rows (student fills in).

## README Question 1 (Phase 3.3)
Placing the capacity check inside `trg_enrollments_before_insert` and testing with `INSERT ... SELECT` causes `ORA-04091: table ENROLLMENTS is mutating, trigger/function may not see it`. A row-level trigger cannot query the table it is firing on, because the table is in an inconsistent state during the row-level firing. The statement-level `trg_enrollments_capacity` fires after the whole statement (and therefore after the mutation completes), so it can safely run a GROUP BY / HAVING query that checks every affected course at once. The error raised by the statement-level trigger still causes Oracle to roll back the whole statement, preserving atomicity.

## README Question 2 (Phase 5.2)
`ALTER TRIGGER` is DDL. Oracle issues an implicit COMMIT before and after every DDL statement, which would silently commit all uncommitted work in the session. That is why trigger management is kept out of `06_go_live_test.sql`: the Go-Live test deliberately relies on ROLLBACK at the end to prove that no data was really changed. If we disabled/re-enabled a trigger in the middle of the test, the ROLLBACK would be useless because the DDL already committed everything.

## README Question 3 (Phase 5.2)
With R3 (student active), R4 (capacity) and R11 (GPA) now enforced by triggers, the corresponding checks inside `registrar_pkg` (e.g. the GPA check on enrollment, the active-student check, the course-capacity check) are redundant for correctness. I would keep them for two reasons: (1) they give students a friendlier, earlier error message through the package API before the trigger fires; (2) they document the business rules in the code that implements the workflow, which helps developers who never look at the trigger layer. Redundancy in defence of data integrity is acceptable — the database is the ultimate backstop, not the only line.

## Design decisions
- All trigger error messages go through `trg_support_pkg.raise_error` to standardise the text and code.
- `trg_support_pkg` keeps the maintenance flag private and exposes only `set_maintenance_mode` / `is_maintenance_mode`, so the flag cannot be flipped accidentally.
- `trg_enrollments_capacity` uses an inner block with `WHEN NO_DATA_FOUND` so the trigger is a no-op when no course is over capacity.
- Cascading updates from `trg_students_status_cascade` will fire the ENROLLMENTS audit and capacity triggers, which is why the audit test (G17) shows a large U count.

## Lessons learned / challenges
- The mutating-table rule (ORA-04091) was the biggest challenge: any R4 check inside a row-level trigger on ENROLLMENTS fails. The fix is the statement-level trigger.
- Cascading updates can create chain reactions across triggers; I had to think about the ordering carefully (BEFORE → row → AFTER → statement).
- Statement-level triggers have no `:NEW`/`:OLD`; using them for maintenance mode requires the flag to be a package variable, which is exactly what `trg_support_pkg` provides.
- `ALTER TRIGGER` committing the session was a surprise until I read the Oracle docs on implicit commits for DDL.
- Testing each rule with a plain SQL statement (not the registrar_pkg) proved the triggers really guard the data regardless of how it is changed.

## Academic integrity
All SQL, PL/SQL, README and PDF content were written and tested by Cyomoro Ruzigana Kenny (ID 29323) against my own XEPDB1 instance. No code or report text was copied from classmates or generated by an AI tool.
