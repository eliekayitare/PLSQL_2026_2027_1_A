# Guarding the Registrar Data — Assignment 6 (Triggers)

**Course:** INSY 8311 – Database Development with PL/SQL  
**Student:** AHISHAKIYE Levis  
**Student ID:** 27972  
**Branch:** `27972_levis_ahishakiye_assignment6`  
**Database:** Oracle Database XE — `XEPDB1`, user `lecturer`  

## 1. How the Triggers Work Together

To guarantee that business rules R1 through R11 are enforced regardless of whether changes are made through the application module (`registrar_pkg`) or via direct DML in SQL Developer, eight database triggers coordinate across `STUDENTS`, `COURSES`, and `ENROLLMENTS`:

* **Shared Infrastructure (`trg_support_pkg` & Assignment 5 Packages):** All custom exceptions route through `trg_support_pkg.raise_error` using standardized error-code constants (`-20101` to `-20109`), ensuring consistent error formatting across every trigger. Maintenance mode (`R10`) is encapsulated behind a private boolean variable (`g_maintenance`) controlled exclusively via `set_maintenance_mode` and read via `is_maintenance_mode`. Grade calculation and score rounding delegate directly to `reg_util_pkg.letter_grade` and `reg_util_pkg.round_score`, while status and threshold constants reuse `reg_constants_pkg`.
* **Table-by-Table Protection:**
  * `STUDENTS`: `trg_students_validate` (`BEFORE INSERT OR UPDATE`) normalizes names/emails and enforces valid statuses (`R1`), while `trg_students_status_cascade` (`AFTER UPDATE OF status`) automatically drops Active enrollments when a student transitions out of `'Active'` (`R8`).
  * `COURSES`: `trg_courses_protect` (`BEFORE DELETE OR UPDATE OF max_students`) prevents deleting courses that still have enrollments (`-20106`) and blocks lowering capacity below current Active enrollment counts (`-20107`) (`R9`).
  * `ENROLLMENTS`: Four triggers guard every write: `trg_enrollments_maintenance` (`BEFORE` statement) blocks changes during maintenance (`R10`), `trg_enrollments_before_insert` (`BEFORE` row) sets defaults and checks student status and 500-level GPA prerequisites (`R2`, `R3`, `R11`), `trg_enrollments_score` (`BEFORE` row) validates/rounds scores and derives grades (`R5`, `R6`), `trg_enrollments_audit` (`AFTER` row) logs every committed row change (`R7`), and `trg_enrollments_capacity` (`AFTER` statement) verifies seat limits across the table (`R4`).
* **Cascade Integration (`R8`):** Because `trg_students_status_cascade` issues a standard `UPDATE` against `ENROLLMENTS`, Oracle automatically fires the `ENROLLMENTS` triggers (`trg_enrollments_maintenance`, `trg_enrollments_audit`, and `trg_enrollments_capacity`). As confirmed in Go-Live test `G7` and `G17`, setting student `1049` to `'Suspended'` automatically wrote a second `'U'` audit record (`status Active -> Dropped`) for enrollment `59` without duplicating audit logic.

## 2. Order in Which Triggers Fire for an `INSERT` on `ENROLLMENTS`

When a row is inserted into `ENROLLMENTS`, Oracle executes the triggers and constraints in this exact sequence:

1. **BEFORE Statement (`trg_enrollments_maintenance`):** Checks `trg_support_pkg.is_maintenance_mode` once before touching any rows. If maintenance mode is active, the entire statement aborts immediately with `-20108`.
2. **BEFORE Row — Step 1 (`trg_enrollments_before_insert`):** Populates default `enrollment_date` (`SYSDATE`) and `status` (`'Active'`) if `NULL`, then queries `STUDENTS` and `COURSES` to verify the student is `'Active'` (`R3`) and meets the $3.0$ GPA requirement for 500-level courses (`R11`).
3. **BEFORE Row — Step 2 (`trg_enrollments_score`):** Guaranteed to run second because of the `FOLLOWS trg_enrollments_before_insert` clause. It validates that any supplied score lies within $[0, 100]$, rounds it to the nearest $0.5$, and derives `:NEW.grade` from the score (`R5`).
4. **Row Insertion & Declarative Constraints:** Oracle writes the row and checks primary key, foreign key (unknown `student_id` or `course_id`), `UNIQUE`, and `CHECK` constraints.
5. **AFTER Row (`trg_enrollments_audit`):** Fires only after the row has passed all `BEFORE` validations and table constraints, recording an `'I'` entry with `:NEW` values into `ENROLLMENT_AUDIT` (`R7`).
6. **AFTER Statement (`trg_enrollments_capacity`):** Runs once after all rows in the statement are inserted and `ENROLLMENTS` is no longer mutating, executing a `GROUP BY / HAVING` query to ensure no course exceeds `max_students` (`R4`). If any course is over capacity, `-20103` is raised and the entire statement is rolled back.

## 3. Design Decisions

* **Email Validation & `NULL` Handling (`R1`):** `trg_students_validate` checks `INSTR(email, '@') > 1` and `INSTR(email, '.', v_at + 1) > v_at + 1` only when `:NEW.email IS NOT NULL`, leaving `NULL` handling to declarative table constraints while ensuring any provided address has a valid local part and domain dot.
* **Overwriting Supplied Grades on `INSERT` (`R5`, `R6`):** In `trg_enrollments_score`, `:NEW.grade` is always overwritten via `reg_util_pkg.letter_grade(:NEW.score)` on both `INSERT` and `UPDATE`. Even if someone inserts a row with an explicit mismatched grade, the trigger forces consistency with the score (or sets it to `NULL` if score is `NULL`).
* **Explicit `NULL`s in Test `G5`:** The `ENROLLMENTS` table already defines column-level `DEFAULT` values for `enrollment_date` and `status`. In `G5`, passing explicit `NULL`s (`VALUES (..., NULL, NULL)`) bypassed the table defaults and proved that `trg_enrollments_before_insert` actively assigns `SYSDATE` and `'Active'`.
* **Literal `'Active'` in the `WHEN` Clause (`R8`):** Oracle SQL `WHEN` clauses on row triggers cannot reference PL/SQL package constants, so `WHEN (old.status = 'Active' and new.status <> 'Active')` uses the string literal `'Active'`, while the trigger body uses `reg_constants_pkg.c_enrollment_active` and `trg_support_pkg.c_enrollment_dropped`.
* **Deterministic Ordering with `FOLLOWS`:** Both `trg_enrollments_before_insert` and `trg_enrollments_score` are `BEFORE EACH ROW` triggers on `ENROLLMENTS`. Adding `FOLLOWS trg_enrollments_before_insert` ensures defaults and student eligibility are checked before score/grade processing.
* **Centralized Error Handling & Transaction Control:** No trigger contains hardcoded error numbers (`-20101`..`-20109`) or `COMMIT`/`ROLLBACK` statements. All errors go through `trg_support_pkg.raise_error`, keeping error messages uniform and preserving transaction atomicity for callers.

## 4. Baseline (Phase 0)

Before creating any triggers, `01_setup_and_baseline.sql` measured existing data anomalies across the 75 enrollments, 50 students, and 15 courses:

| Query | Rows returned | Interpretation |
|---|---|---|
| **Grade mismatches** | `13` | 13 existing graded rows had letter grades inconsistent with the R5 scale (e.g., enrollment `2` had score `88` stored as `'A'` instead of `'B'`, and enrollment `16` had `78.5` stored as `'B'` instead of `'C'`). |
| **Capacity check** | `0` | Empty result (valid answer): no course currently had more `'Active'` enrollments than its `max_students` limit. |
| **Formatting check** | `0` | Empty result: all 50 existing student records already had lowercase emails and proper-case names. |

## 5. README Questions

### Question 1 (Phase 3): Mutating-Table Error (`ORA-04091`) on Row-Level Capacity Check
When rule `R4` was placed inside a `BEFORE INSERT FOR EACH ROW` trigger (`trg_exp_capacity_row`) and tested with a multi-row `INSERT ... SELECT` inserting students `1020` and `1021` into `ENG101`, Oracle raised:
> `ORA-04091: table LECTURER.ENROLLMENTS is mutating, trigger/function may not see it` (`SQLCODE = -4091`).

**Meaning & Solution:** While a row-level trigger executes during a DML statement, the target table (`ENROLLMENTS`) is actively changing ("mutating"), so Oracle forbids querying it from inside the row trigger to prevent inconsistent reads across partially modified rows. Moving the check to an `AFTER INSERT OR UPDATE OF status` **statement-level** trigger (`trg_enrollments_capacity`) solves this because the trigger fires once *after* all rows have been modified and the table is stable again. If the `GROUP BY / HAVING` query detects any course over `max_students`, raising `-20103` rolls back the entire statement cleanly.

### Question 2 (Phase 5): DDL Implicit Commits & Trigger Management Isolation
`ALTER TRIGGER` is a Data Definition Language (DDL) statement. In Oracle, every DDL statement issues an **implicit `COMMIT` immediately before and immediately after** it executes. 

If `ALTER TRIGGER ... DISABLE/ENABLE` were placed inside `06_go_live_test.sql`, it would permanently commit the Go-Live test mutations (`G1`–`G17`) to the database and make the final `ROLLBACK` in `G18` useless. Keeping trigger management in a separate script (`07_trigger_management.sql`) ensures `06_go_live_test.sql` runs inside a single reversible transaction. Inside `07_trigger_management.sql`, the exact order `DISABLE` (DDL commit) $\rightarrow$ `UPDATE` $\rightarrow$ verify 0 audit rows $\rightarrow$ `ROLLBACK` (undoes the test update) $\rightarrow$ `ENABLE` (DDL commit) tests trigger disabling safely without leaving dirty data behind.

### Question 3 (Phase 5): Redundancy Between `registrar_pkg` and Database Triggers
Now that database triggers enforce `R3`, `R4`, and `R11` on every `INSERT` into `ENROLLMENTS`, the pre-check logic inside `registrar_pkg.can_enroll` (checking whether the student is `'Active'`, whether `seats_left > 0`, and whether GPA $\ge 3.0$ for 500-level courses) duplicates what the triggers already guarantee at the table level.

**Decision — Keep Both (Defense in Depth):** I would **keep** the checks in `registrar_pkg.can_enroll` rather than deleting them. In Assignment 5, `registrar_pkg` was designed to inspect eligibility gracefully, record structured rejection logs, and return user-friendly status messages without aborting a batch workflow with an unhandled `ORA-20xxx` exception. Meanwhile, the triggers act as an unbypassable safety net at the database layer whenever someone modifies tables directly via SQL or external scripts.

## 6. Testing and Verification

* **Phase 1 (`02_trg_support_pkg.sql`):** Compiled `trg_support_pkg` cleanly. Verified `raise_error` returned `SQLCODE = -20103` (`ORA-20103: Course is full: CS202 has 25 of 25 seats taken`) and `-20104` (`ORA-20104: Invalid score`), toggled `set_maintenance_mode(TRUE/FALSE)`, and confirmed `reg_util_pkg.letter_grade` and `round_score` worked as expected.
* **Phases 2 & 3 (`03_validation_triggers.sql` & `04_audit_cascade_triggers.sql`):** All eight triggers compiled with `No errors` and showed `ENABLED` in `USER_TRIGGERS`. Verified the `ORA-04091` experiment trigger failed as expected on `INSERT ... SELECT`, dropped it, and confirmed the statement-level `trg_enrollments_capacity` allowed the 2-row insert when seats were available.
* **Phase 4 (`05_report_pkg_audit.sql`):** Recompiled `report_pkg` with `audit_report` using an explicit outer cursor (`OPEN`/`FETCH`/`CLOSE`) and a parameterized inner cursor `FOR` loop; verified both `tuition_for_student(1001)` (`2100000`) and empty audit output.
* **Phase 5 (`06_go_live_test.sql` & `07_trigger_management.sql`):** Executed all 18 Go-Live tests (`G1`–`G18`) in one session. Every test passed (`G1` fixed all 13 legacy grade mismatches across 71 updated rows; `G17` recorded `I = 1, U = 73, D = 0` across 72 enrollments; `G18` rolled everything back to `75` enrollments, `50` students, `35` seats in course `115`, and `0` audit rows). The only expected variance was that the `G5` enrollment received `enrollment_id = 164` rather than `76` because Oracle sequences do not roll back after earlier test runs.

## 7. Lessons Learned

* **Statement-Level vs. Row-Level Boundaries:** Row-level triggers are ideal for single-row data normalization (`:NEW` assignments) and parent lookups (`STUDENTS`/`COURSES`), whereas aggregate cross-row invariants (`R4` seat counts) belong in `AFTER` statement triggers to avoid `ORA-04091`.
* **Cascading Trigger Chains:** Understanding how an `AFTER UPDATE` trigger on `STUDENTS` (`R8`) naturally triggers `BEFORE`/`AFTER` triggers on `ENROLLMENTS` (`R7`, `R10`) eliminates duplicate auditing code while preserving full traceability.
* **Transaction Hygiene Around DDL:** Separating DDL (`ALTER TRIGGER`) from DML test transactions is essential because implicit commits cannot be undone by `ROLLBACK`.

## 8. Challenges Faced

* **Trigger Firing Order on `ENROLLMENTS`:** Initially, two `BEFORE INSERT` row triggers (`trg_enrollments_before_insert` and `trg_enrollments_score`) competed on `ENROLLMENTS`. Adding `FOLLOWS trg_enrollments_before_insert` ensured student eligibility and default values were resolved before score validation ran.
* **Bypassing Table Defaults in `G5`:** Because `ENROLLMENTS` already had table-level `DEFAULT` clauses on `enrollment_date` and `status`, omitting those columns in `INSERT` would test the table default rather than `trg_enrollments_before_insert`. Passing explicit `NULL`s in `G5` confirmed the trigger logic itself populated `SYSDATE` and `'Active'`.

## 9. How to Run the Project

1. Connect to `XEPDB1` as `lecturer` in Oracle SQL Developer (ensure Assignment 5 packages `reg_constants_pkg`, `reg_util_pkg`, and `registrar_pkg` are already compiled).
2. Enable output in your session:
   ```sql
   SET SERVEROUTPUT ON SIZE UNLIMITED;
   ```
3. Run the scripts in exact numerical order using **Run Script (F5)**:
   1. `01_setup_and_baseline.sql` (creates `ENROLLMENT_AUDIT`, `ENROLLMENT_AUDIT_SEQ`, and captures baseline counts)
   2. `02_trg_support_pkg.sql` (compiles `trg_support_pkg` and runs Phase 1 unit tests)
   3. `03_validation_triggers.sql` (creates the 4 `BEFORE` row-level validation triggers)
   4. `04_audit_cascade_triggers.sql` (creates the audit, cascade, maintenance, and capacity triggers, including the `ORA-04091` experiment)
   5. `05_report_pkg_audit.sql` (adds `audit_report` to `report_pkg`)
   6. `06_go_live_test.sql` (runs tests `G1`–`G18` in a single session and ends with `ROLLBACK` — **do not `COMMIT`**)
   7. `07_trigger_management.sql` (verifies `USER_TRIGGERS`, tests disabling/enabling `trg_enrollments_audit`, and re-runs baseline queries)