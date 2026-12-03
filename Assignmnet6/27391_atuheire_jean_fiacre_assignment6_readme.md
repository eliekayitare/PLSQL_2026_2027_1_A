# Assignment 6: Guarding the Registrar Data — Triggers

* **Student:** Atuheire Jean Fiacre (ID: 27391)
* **Course:** INSY 8311 — Database Development with PL/SQL
* **Branch:** `27391_atuheire_jean_fiacre_assignment6`
* **Folder:** `Assignment6/`

---

## 1. Overview & Project Structure

This project enforces registrar business rules (R1–R11) directly inside the Oracle database (`XEPDB1`) using row-level and statement-level triggers supported by `trg_support_pkg` and existing Assignment 5 packages (`reg_util_pkg` and `report_pkg`), so data integrity holds even when staff bypass the application layer and run direct SQL statements.

```text
Assignment6/
├── 01_setup_and_baseline.sql        # Phase 0: ENROLLMENT_AUDIT table/sequence & 3 SQL baseline queries
├── 02_trg_support_pkg.sql           # Phase 1: Error constants (-20101..-20109), raise_error, maintenance mode
├── 03_validation_triggers.sql       # Phase 2: BEFORE row-level validation triggers (R1-R3, R5, R6, R9, R11)
├── 04_audit_cascade_triggers.sql    # Phase 3: Audit, cascade, statement capacity & maintenance triggers (R4, R7, R8, R10)
├── 05_report_pkg_audit.sql          # Phase 4: Updated report_pkg adding audit_report(p_since)
├── 06_go_live_test.sql              # Phase 5.1: Plain-SQL Go-Live test suite (G1-G18) ending in ROLLBACK
├── 07_trigger_management.sql        # Phase 5.2: DBA trigger inspection, disable/enable check & baseline re-run
├── README.md                        # Architecture, trigger execution order, baseline notes & Q1-Q3 answers
└── 27391_atuheire_jean_fiacre_assignment6.pdf  # Full code, execution screenshots & completed G1-G18 table
```

---

## 2. How Triggers Work Together & Execution Order on `INSERT` into `ENROLLMENTS`

When a plain `INSERT` statement runs against `ENROLLMENTS`, Oracle fires the attached triggers in a deterministic sequence across statement and row levels:

1. **`trg_enrollments_maintenance` (`BEFORE` Statement — Rule R10):** Fires first before any row is processed. Checks `trg_support_pkg.is_maintenance_mode` and immediately blocks the statement with `ORA-20108` if maintenance mode is active.
2. **`trg_enrollments_before_insert` (`BEFORE` Row — Rules R2, R3, R11):** Supplies default `enrollment_date` (`SYSDATE`) and `status` (`'Active'`) when omitted, verifies the student's status is `'Active'` (`ORA-20102`), and verifies `GPA >= 3.0` for 500-level courses (`ORA-20109`).
3. **`trg_enrollments_score` (`BEFORE` Row — Rules R5, R6):** Validates that any supplied score is within `0..100` (`ORA-20104`), rounds it via `reg_util_pkg.round_score`, and automatically sets `:NEW.grade` via `reg_util_pkg.letter_grade` (or `NULL` if score is `NULL`).
4. **`trg_enrollments_audit` (`AFTER` Row — Rule R7):** Writes an `'I'` audit entry into `ENROLLMENT_AUDIT` recording `:NEW` status, score, and grade along with `USER` and `SYSTIMESTAMP`.
5. **`trg_enrollments_capacity` (`AFTER` Statement — Rule R4):** Executes after all rows in the statement finish and queries `COURSES` + `ENROLLMENTS` (`GROUP BY` / `HAVING COUNT(*) > max_students`), raising `ORA-20103` and rolling back the statement if any course exceeded its seat limit.

Across related tables, **`trg_students_validate`** (`BEFORE` row on `STUDENTS`, Rule R1) normalizes names (`INITCAP(TRIM(...))`) and e-mails (`LOWER(TRIM(...))`) while validating format and allowed statuses (`ORA-20101`); **`trg_students_status_cascade`** (`AFTER` row on `STUDENTS`, Rule R8) cascades a change from `'Active'` to another status by setting that student's `'Active'` enrollments to `'Dropped'` (which in turn fires `trg_enrollments_audit` and `trg_enrollments_capacity`); and **`trg_courses_protect`** (`BEFORE` row on `COURSES`, Rule R9) blocks deleting courses with enrollments (`ORA-20106`) or lowering `max_students` below current active enrollments (`ORA-20107`).

---

## 3. Phase 0 SQL Baseline Results

Before creating any triggers, `01_setup_and_baseline.sql` measured existing data quality:

* **Baseline Query 1 (Grade mismatches vs. Rule R5):** `[Record exact row count from your Phase 0 output, e.g., X rows]` — Existing graded enrollments where stored letter grade did not match the score-derived grade (remediated in Go-Live test `G1`).
* **Baseline Query 2 (Capacity check — Active enrollments > `max_students`):** `[Record exact row count from your Phase 0 output, e.g., 0 rows]` — No courses exceeded their configured `max_students` at baseline.
* **Baseline Query 3 (Student formatting check — mixed-case email or non-`INITCAP` name):** `[Record exact row count from your Phase 0 output, e.g., X rows]` — Students needing normalization on `email`, `first_name`, or `last_name`.

---

## 4. Answers to Assignment Questions (Phases 3 & 5)

### Question 1 (Phase 3): Mutating-Table Error (`ORA-04091`) & Statement-Level Capacity Check
* **Experiment & Observation:** Placing the Rule R4 capacity query (`SELECT COUNT(*) FROM enrollments WHERE course_id = :NEW.course_id ...`) inside the row-level trigger `trg_enrollments_before_insert` and running a multi-row `INSERT INTO enrollments SELECT ...` raised **`ORA-04091: table ...ENROLLMENTS is mutating, trigger/function may not see it`**.
* **What `ORA-04091` Means:** While a DML statement is actively modifying rows of `ENROLLMENTS`, Oracle prevents row-level triggers on that same table from querying it because the table is in an inconsistent, mid-statement state where different rows might see partial results.
* **Why `trg_enrollments_capacity` (`AFTER` Statement) Solves It:** A statement-level `AFTER INSERT OR UPDATE OF status` trigger fires once all row changes for the statement have completed, when `ENROLLMENTS` is stable and safe to aggregate with `GROUP BY` and `HAVING`. If any course exceeds `max_students`, raising `-20103` rolls back the entire statement cleanly.

### Question 2 (Phase 5): `ALTER TRIGGER` as DDL and Transaction Boundaries
* `ALTER TRIGGER ... DISABLE` and `ALTER TRIGGER ... ENABLE` are **DDL (Data Definition Language)** statements.
* In Oracle, every DDL statement executes an **implicit `COMMIT`** immediately before and after running. If `ALTER TRIGGER` were placed inside `06_go_live_test.sql`, it would permanently commit the test rows created in `G1`–`G17` and prevent `ROLLBACK` at `G18` from restoring the database to its original baseline state. Keeping trigger management in `07_trigger_management.sql` preserves clean transactional isolation for the Go-Live test.

### Question 3 (Phase 5): Redundant Checks in Assignment 5 `registrar_pkg`
* Now that database triggers enforce **Rule R3** (active student status via `trg_enrollments_before_insert`), **Rule R4** (course seat capacity via `trg_enrollments_capacity`), and **Rule R11** (minimum 3.0 GPA for 500-level courses via `trg_enrollments_before_insert`), those same validation checks inside `registrar_pkg` overlap with the trigger layer.
* **Decision — Keep Both Layers:** I chose to **keep** the pre-checks in `registrar_pkg` while relying on the triggers as the authoritative guard. In `registrar_pkg`, pre-checks return clean `OUT` status messages (`Rejected: ...`) and log `ENROLL_REJECTED` without raising unhandled exceptions during normal application workflows, whereas the database triggers guarantee that no direct SQL session, script, or external tool can ever bypass the rules.

---

## 5. Challenges Faced & Lessons Learned

* **Trigger Header & Error Standardization:** Adding standardized comment headers to all 8 triggers and routing every rejection through `trg_support_pkg.raise_error` with named constants (`c_err_*`) kept error messages consistent and maintainable without hardcoded numbers.
* **Avoiding Mutating Tables (`ORA-04091`):** Separating row-level checks (looking up parent `STUDENTS` and `COURSES` rows) from table-wide child counts (`AFTER` statement trigger on `ENROLLMENTS`) eliminated mutating-table errors during multi-row operations.
* **Cascading Triggers & Audit Trail:** Observing `trg_students_status_cascade` update `ENROLLMENTS` and automatically fire `trg_enrollments_score`, `trg_enrollments_audit`, and `trg_enrollments_capacity` demonstrated how chained triggers maintain full audit history (`ENROLLMENT_AUDIT`) even during cascading updates.