# INSY 8311 — Assignment 6: Guarding the Registrar Data (Database Triggers)

**Student:** Kelly Tuyisenge  
**Student ID:** 28417  
**Branch:** `28417_kelly_tuyisenge_assignment6`  
**Course:** INSY 8311 — Database Development with PL/SQL (AUCA)  
**Target Schema:** `LECTURER` (`XEPDB1`)  

---

## 1. Repository Structure

```text
Assignment6/
├── 01_setup_and_baseline.sql                  # Phase 0: ENROLLMENT_AUDIT table, sequence & 3 baseline queries
├── 02_trg_support_pkg.sql                     # Phase 1: trg_support_pkg spec, body & verification block
├── 03_validation_triggers.sql                 # Phase 2: Row-level BEFORE validation triggers (R1–R3, R5–R6, R9, R11)
├── 04_audit_cascade_triggers.sql              # Phase 3: Audit, cascade & statement-level triggers (R4, R7, R8, R10)
├── 05_report_pkg_audit.sql                    # Phase 4: Updated report_pkg with audit_report procedure
├── 06_go_live_test.sql                        # Phase 5: Plain-SQL Go-Live test suite (G1–G18) + ROLLBACK
├── 07_trigger_management.sql                  # Phase 5: DBA trigger management, disable/enable test & final checks
├── README.md                                  # Architecture, firing order, baseline counts & README answers
└── 28417_kelly_tuyisenge_assignment6.pdf      # Complete technical report, source code, outputs & Go-Live table
```

---

## 2. Phase 0.2 — SQL Baseline Row Counts

Before creating any triggers, three plain-SQL baseline queries were executed on the `LECTURER` schema to measure existing data quality:

| Baseline Check | Query Purpose | Rows Returned | Notes |
| :--- | :--- | :---: | :--- |
| **Query 1: Grade Mismatches** | Graded enrollments whose stored letter grade disagrees with Rule R5 (`score` rounding & grade scale) | **13 rows** | Out of **70** total enrollment rows (**66** with non-null scores) |
| **Query 2: Capacity Check** | Courses whose active enrollment count exceeds `max_students` | **0 rows** | Empty result confirmed: all courses were within capacity at baseline |
| **Query 3: Formatting Check** | Students with non-lowercase emails or non-`INITCAP` first/last names | **0 rows** | All 50 baseline student records already matched the required case format |

---

## 3. How the Triggers Work Together & Firing Order for `INSERT` on `ENROLLMENTS`

The solution combines **trg_support_pkg** (error constants `-20101` to `-20109`, centralized `raise_error`, and the private maintenance-mode flag), **reg_util_pkg** (`round_score` and `letter_grade` from Assignment 5), and **eight triggers** enforcing Rules **R1–R11**:

1. **Before any row is processed (`BEFORE STATEMENT`):**  
   **`trg_enrollments_maintenance`** checks `trg_support_pkg.is_maintenance_mode`. If `TRUE`, the entire DML statement is immediately blocked with `-20108` (`c_err_maintenance_mode`) before any row-level validation runs.
2. **For each inserted row (`BEFORE EACH ROW`):**  
   - **`trg_enrollments_before_insert`** fills in missing `enrollment_date` (`SYSDATE`) and `status` (`'Active'`) per **R2**, then queries `STUDENTS` and `COURSES` to ensure the student's status is `'Active'` (**R3**, `-20102`) and that 500-level courses require `GPA >= 3.0` (**R11**, `-20109`).
   - **`trg_enrollments_score`** validates that any supplied score lies within `0..100` (**R5**, `-20104`), rounds it via `reg_util_pkg.round_score`, and derives `:NEW.grade` via `reg_util_pkg.letter_grade` (or keeps `grade` `NULL` when `score` is `NULL`).
3. **After each row is inserted (`AFTER EACH ROW`):**  
   - **`trg_enrollments_audit`** writes an `'I'` record into `ENROLLMENT_AUDIT` with `NULL` old values and the new `status`, `score`, and `grade` (**R7**).
4. **After the full statement completes (`AFTER STATEMENT`):**  
   - **`trg_enrollments_capacity`** runs a single `GROUP BY / HAVING` query across `ENROLLMENTS` and `COURSES` to verify that no course's `'Active'` enrollment count exceeds `max_students` (**R4**). If any course is over capacity, `trg_support_pkg.raise_error(c_err_course_full, ...)` (`-20103`) is raised, rolling back the entire statement.

*(Note: Because Oracle does not guarantee firing order between two `BEFORE EACH ROW` triggers on the same table unless a `FOLLOWS` clause is used, `trg_enrollments_before_insert` and `trg_enrollments_score` operate on disjoint columns—metadata/eligibility vs. score/grade—so neither depends on the other's mutations.)*

---

## 4. Design Decisions, Challenges & Lessons Learned

- **Centralized Error & State Management (`trg_support_pkg`):** Keeping all error codes as package constants (`c_err_*`) and routing every failure through `trg_support_pkg.raise_error` prevented hardcoded error numbers inside triggers and ensured consistent `ORA-2010x` formatting. Storing `g_maintenance_mode` as a private package body variable initialized to `FALSE` guarantees callers can only toggle it via `set_maintenance_mode`.
- **Preventing `ORA-02292` with Friendly Domain Errors (`trg_courses_protect`):** Handling `DELETE` in a `BEFORE EACH ROW` trigger on `COURSES` lets the database raise `-20106` (`c_err_course_in_use`) before Oracle's foreign-key constraint throws a raw `ORA-02292` integrity violation.
- **Schema Baseline Difference:** My `LECTURER` schema instance contained **70** baseline enrollment rows (**66** with non-null scores) rather than the **75** rows (**71** scored) shown in the assignment's sample table. Consequently, `G1` updated **66** rows and `G17` recorded `U=68` (66 from `G1` + 1 cascade drop in `G7` + 1 score update in `G12`), while all 18 tests passed every rule check cleanly.
- **Challenge — Mutating Table (`ORA-04091`):** Attempting to count active enrollments inside a row-level `ENROLLMENTS` trigger failed on multi-row `INSERT ... SELECT` statements; moving R4 to an `AFTER STATEMENT` trigger resolved the issue cleanly.

---

## 5. Answers to README Questions (Phases 3 & 5)

### Question 1 (Phase 3.3): Why does putting Rule R4 inside `trg_enrollments_before_insert` fail on `INSERT ... SELECT`, and how does a statement-level trigger solve it?
When a row-level trigger on `ENROLLMENTS` queries `ENROLLMENTS` (`SELECT COUNT(*) FROM enrollments WHERE course_id = :NEW.course_id ...`) while a multi-row `INSERT ... SELECT` is mid-execution, Oracle raises **`ORA-04091: table LECTURER.ENROLLMENTS is mutating, trigger/function may not see it`**. Because rows are being inserted one by one inside an incomplete statement, reading the table mid-flight would yield inconsistent counts depending on row processing order.

Moving Rule **R4** into **`trg_enrollments_capacity` (`AFTER INSERT OR UPDATE OF status ON enrollments` — statement level)** solves this because all row-level changes from the statement have already been applied to the table buffer before the `AFTER STATEMENT` trigger executes. The trigger can safely run one aggregate `GROUP BY / HAVING` query across `ENROLLMENTS` and `COURSES`, and if any course exceeds `max_students`, raising `-20103` automatically undoes the entire statement.

### Question 2 (Phase 5.2): What does `ALTER TRIGGER` (DDL) do to uncommitted session changes, and why is trigger management kept out of `06_go_live_test.sql`?
`ALTER TRIGGER ... DISABLE` and `ALTER TRIGGER ... ENABLE` are **DDL (Data Definition Language)** statements. In Oracle, every DDL statement issues an **implicit `COMMIT` immediately before and immediately after** it executes.

If trigger management commands were placed inside `06_go_live_test.sql`, disabling or re-enabling a trigger would permanently commit all prior test inserts, updates, and deletes in the session—making the final `ROLLBACK` in `G18` unable to restore the database to its original baseline state. Keeping `07_trigger_management.sql` in its own separate script preserves transactional isolation during the Go-Live test run.

### Question 3 (Phase 5.2): Which checks inside Assignment 5's `registrar_pkg` became redundant once triggers enforce R3, R4, and R11, and should they be kept or removed?
In Assignment 5's `registrar_pkg` (specifically the student registration/enrollment procedure), the pre-insert validation checks for **student `'Active'` status (R3)**, **course seat capacity (`active_count < max_students`, R4)**, and **500-level course `GPA >= 3.0` prerequisite (R11)** are now duplicated by `trg_enrollments_before_insert` and `trg_enrollments_capacity`.

**Recommendation — Keep them in `registrar_pkg` (Defense in Depth):**  
Even though the database triggers now guarantee data integrity regardless of entry point, keeping the checks inside `registrar_pkg` is better practice for three reasons:
1. **Faster failure & clearer application-level flow:** Validating inputs in the PL/SQL API before executing DML avoids unnecessary trigger overhead and partial statement rollbacks.
2. **Consistent error contract:** Both the package API and the triggers raise the exact same standardized `trg_support_pkg` error codes (`-20102`, `-20103`, `-20109`), so callers receive uniform error handling whether they call the package or run direct SQL.
3. **Safety net if triggers are temporarily disabled:** During administrative maintenance or bulk data loads where triggers might be disabled, the package layer still protects business rules for normal application users.
