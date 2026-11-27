# Assignment 6 – Guarding the Registrar Data (Triggers)
**Course:** INSY 8311 – Database Development with PL/SQL  
**Student:** Melissa | **ID:** 28478  
**Deadline:** Sunday 3rd December 2026

---

## 1. How the Triggers Work Together

The triggers form three layers of protection on the STUDENTS, ENROLLMENTS and COURSES tables:

**Layer 1 — BEFORE row-level triggers (validation)**
These fire first, before any row is written. They clean the data (normalise names and email), fill in defaults, and reject invalid values immediately.

- `trg_students_validate` — cleans STUDENTS data on INSERT/UPDATE
- `trg_enrollments_before_insert` — enforces student active status and GPA rules on INSERT
- `trg_enrollments_score` — rounds scores, auto-computes grades, blocks grade-only changes
- `trg_courses_protect` — blocks deletion of enrolled courses and capacity reductions below active count

**Layer 2 — AFTER row-level trigger (audit)**
Fires after each row is written, recording what changed.

- `trg_enrollments_audit` — writes one row to ENROLLMENT_AUDIT for every I/U/D on ENROLLMENTS

**Layer 3 — BEFORE/AFTER statement-level triggers**
Fire once per statement, not once per row.

- `trg_enrollments_maintenance` — BEFORE statement, blocks all DML when maintenance mode is ON
- `trg_enrollments_capacity` — AFTER statement, runs a GROUP BY query to detect overcrowding
- `trg_students_status_cascade` — AFTER row with WHEN clause, drops Active enrollments when a student becomes inactive

---

## 2. Order Triggers Fire for an INSERT on ENROLLMENTS

For a single-row INSERT into ENROLLMENTS, the triggers fire in this order:

1. `trg_enrollments_maintenance` — BEFORE STATEMENT — checks maintenance mode
2. `trg_enrollments_before_insert` — BEFORE ROW — validates student status and GPA, fills defaults
3. `trg_enrollments_score` — BEFORE ROW — validates score (if provided), rounds it and sets grade
4. The row is written to the table
5. `trg_enrollments_audit` — AFTER ROW — writes the audit record
6. `trg_enrollments_capacity` — AFTER STATEMENT — checks GROUP BY for overcrowding

If any BEFORE trigger raises an error, the row is never written and no AFTER trigger fires.

---

## 3. Design Decisions

**Why trg_enrollments_capacity is STATEMENT-level, not ROW-level:**
A row-level BEFORE trigger sees only the row being processed, not other rows inserted in the same statement. An `INSERT ... SELECT` inserting multiple students into a full course would pass the check for each individual row (the table still looks not-full during the row-level phase) but result in overcrowding after all rows are written. The statement-level AFTER trigger runs one GROUP BY query after the whole statement and correctly detects the violation.

**Why all error codes go through trg_support_pkg.raise_error:**
Consistency. Every error message follows the same format (`ORA-20xxx: standard text: detail`). No trigger types a literal number like `-20103` — they all use the named constant. If a constant value ever changes, it only needs updating in one place.

**Why trg_enrollments_maintenance is STATEMENT-level:**
Maintenance mode is a session-wide lock on the table. A single statement-level trigger blocks the entire DML operation with one check. A row-level trigger would fire once per row, adding redundant checks for multi-row statements.

**Why the WHEN clause on trg_students_status_cascade:**
The WHEN clause `(OLD.status = 'Active' AND NEW.status <> 'Active')` means the trigger body only runs when a student actually moves away from Active. Without it, every update to STUDENTS (including unrelated changes like fixing a name) would run the cascade unnecessarily.

---

## 4. README Answers

### Answer 1 (Phase 3) — Row-level vs statement-level for capacity check

I first tried putting the capacity check inside `trg_enrollments_before_insert` (a BEFORE ROW trigger). When I ran a simple single-row INSERT it worked correctly. But when I ran an `INSERT ... SELECT` statement inserting multiple rows at once, all rows passed the check because each row-level firing checked the table before any of the new rows were committed — the count appeared valid for every row even though the total would exceed the limit.

The error I got when trying to query the same table in the row-level trigger was `ORA-04091: table ENROLLMENTS is mutating`. This is the mutating-table problem: a row-level trigger cannot query the table it is defined on during the same DML statement.

The statement-level `trg_enrollments_capacity` solves both problems. It fires once after the entire INSERT/UPDATE is done, can safely query the table, and catches overcrowding regardless of how many rows were inserted.

### Answer 2 (Phase 5) — ALTER TRIGGER and implicit COMMIT

`ALTER TRIGGER` is a DDL statement. In Oracle, every DDL statement issues an implicit COMMIT before it executes. This means any uncommitted DML in the same session is permanently saved the moment `ALTER TRIGGER` runs — there is no way to roll it back afterwards.

This is why trigger management is in a separate script from the Go-Live test. The test must end with a clean `ROLLBACK` to restore the original data. If we ran `ALTER TRIGGER` inside the same session before the `ROLLBACK`, the implicit COMMIT would permanently save the test data we were trying to undo.

### Answer 3 (Phase 5) — Redundant checks in registrar_pkg

After the triggers are in place, these checks inside `registrar_pkg` are technically redundant:

- **Student-active check** in `can_enroll` — `trg_enrollments_before_insert` now rejects inactive students at the INSERT level.
- **Capacity check** in `can_enroll` — `trg_enrollments_capacity` blocks overcrowding at the statement level.
- **Score range check** in `record_score` — `trg_enrollments_score` now rejects out-of-range scores.

**I would keep all these checks in registrar_pkg.** The procedure gives a clear, user-friendly message before the INSERT/UPDATE even begins. The trigger only fires after the DML starts, raising `ORA-20xxx` which is less readable for end users calling the procedure. Defence in depth also means that if a trigger is accidentally disabled (which the trigger management script demonstrates is easy to do), the procedures still protect the data. Two layers of protection are better than one.

---

## 5. Challenges Faced

**Mutating-table error (ORA-04091):** When I first tried to put the capacity check inside a row-level trigger, Oracle raised ORA-04091 because the trigger was querying the same table it was defined on. Moving the check to a statement-level AFTER trigger solved this completely.

**WHEN clause syntax:** The WHEN clause in `trg_students_status_cascade` does not use `:OLD` and `:NEW` — it uses `OLD` and `NEW` without the colon. The colon is only used inside the trigger body, not in the WHEN clause.

**Trigger firing order with INSERTING/UPDATING predicates:** In `trg_enrollments_score`, using `UPDATING('GRADE')` only checks if the GRADE column is in the UPDATE statement, not whether the value actually changed. I had to structure the logic carefully so that updating a score (which also sets the grade) is not incorrectly caught by the grade-change check.

**Re-creating report_pkg without breaking existing code:** Adding `audit_report` to `report_pkg` required re-creating both the spec and body. I kept all existing procedures identical so nothing that called the package would break.

---

## 6. Lessons Learned

- Triggers enforce rules at the database level regardless of how data is changed — through a package, direct SQL or any other path. They are the last line of defence.
- The mutating-table restriction exists to prevent inconsistent reads during a DML statement. Statement-level triggers are the clean solution when you need to look at aggregate counts on the same table.
- DDL statements (like ALTER TRIGGER) issue implicit commits. This has real consequences for transaction management and is why trigger administration must be kept separate from application test scripts.
- The WHEN clause is a powerful optimisation — it prevents the trigger body from running at all when the condition is false, reducing overhead on every row update.
- Defence in depth (keeping checks both in procedures and in triggers) is better practice than relying on triggers alone, because triggers can be disabled.
