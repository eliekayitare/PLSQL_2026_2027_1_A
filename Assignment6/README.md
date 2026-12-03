# Assignment 6: Database Triggers & Business Rule Automation

- **Student Name:** Kelly Tuyisenge
- **Student ID:** 28417
- **Course:** Oracle PL/SQL Database Programming
- **Schema:** `Lecturer`
- **Repository Folder:** `Assignment6/`

---

## 1. Overview & Architecture

This project implements an event-driven business rule, validation, cascading update, and audit logging layer on top of the University Course Registration schema (`STUDENTS`, `COURSES`, `ENROLLMENTS`, and `ENROLLMENT_AUDIT`). All eight triggers coordinate through a shared support package (`TRG_SUPPORT_PKG`) and reuse the grading/rounding utilities built in `REG_UTIL_PKG`.

### Scripts Delivered

| Script | Phase | Purpose |
| :--- | :--- | :--- |
| `01_setup_and_baseline.sql` | Phase 0 | Creates `ENROLLMENT_AUDIT` and `ENROLLMENT_AUDIT_SEQ` (idempotently) and captures baseline data anomalies before triggers are installed. |
| `02_trg_support_pkg.sql` | Phase 1 | Creates `TRG_SUPPORT_PKG` with standardized `-20101` to `-20109` error constants, `raise_error`, and session-level maintenance-mode state. |
| `03_validation_triggers.sql` | Phase 2 | Creates the four row-level `BEFORE` validation and normalization triggers (`R1`, `R2`, `R3`, `R5`, `R6`, `R9`, `R11`). |
| `04_audit_cascade_triggers.sql` | Phase 3 | Creates the row-level `AFTER` audit trail (`R7`), student status cascade (`R8`), and statement-level maintenance guard (`R10`). |
| `05_capacity_compound_trg.sql` | Phase 4 | Creates the compound trigger `TRG_ENROLLMENTS_CAPACITY` (`R4`) to enforce course capacity on multi-row DML without `ORA-04091`. |
| `06_trigger_test_suite.sql` | Phase 5 | Automated PL/SQL test harness verifying all 11 business rules (`R1`–`R11`) with rollback isolation (`12/12` passing). |
| `07_trigger_management.sql` | Phase 5 | Demonstrates controlled trigger `DISABLE`/`ENABLE` during data maintenance, verifies all 8 triggers `ENABLED`, and confirms `0` baseline anomalies remain. |

---

## 2. Trigger Inventory & Business Rule Coverage

| Trigger Name | Table | Timing & Level | Events | Rules | Error Codes Raised |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `TRG_STUDENTS_VALIDATE` | `STUDENTS` | `BEFORE` / `ROW` | `INSERT OR UPDATE` | R1 | `-20101` |
| `TRG_ENROLLMENTS_BEFORE_INSERT` | `ENROLLMENTS` | `BEFORE` / `ROW` | `INSERT` | R2, R3, R11 | `-20102`, `-20109` |
| `TRG_ENROLLMENTS_SCORE` | `ENROLLMENTS` | `BEFORE` / `ROW` | `INSERT OR UPDATE OF score, grade` | R5, R6 | `-20104`, `-20105` |
| `TRG_COURSES_PROTECT` | `COURSES` | `BEFORE` / `ROW` | `DELETE OR UPDATE OF max_students` | R9 | `-20106`, `-20107` |
| `TRG_ENROLLMENTS_AUDIT` | `ENROLLMENTS` | `AFTER` / `ROW` | `INSERT OR UPDATE OR DELETE` | R7 | — |
| `TRG_STUDENTS_STATUS_CASCADE` | `STUDENTS` | `AFTER` / `ROW` | `UPDATE OF status` | R8 | — |
| `TRG_ENROLLMENTS_MAINTENANCE` | `ENROLLMENTS` | `BEFORE` / `STATEMENT` | `INSERT OR UPDATE OR DELETE` | R10 | `-20108` |
| `TRG_ENROLLMENTS_CAPACITY` | `ENROLLMENTS` | `COMPOUND` (`AFTER ROW` + `AFTER STMT`) | `INSERT OR UPDATE OF course_id, status` | R4 | `-20103` |

---

## 3. Solving the Mutating-Table Problem (`ORA-04091`)

A naive `AFTER INSERT OR UPDATE` row-level trigger on `ENROLLMENTS` that runs `SELECT COUNT(*) FROM enrollments WHERE course_id = :new.course_id` fails with **`ORA-04091: table LECTURER.ENROLLMENTS is mutating, trigger/function may not see it`** whenever a multi-row `INSERT` or `UPDATE` touches `ENROLLMENTS`.

`TRG_ENROLLMENTS_CAPACITY` resolves this using a **compound trigger**:
1. **`AFTER EACH ROW`:** Records `:new.course_id` (and `:old.course_id` on updates) in a statement-scoped associative array (`g_affected_courses`) without querying `ENROLLMENTS`.
2. **`AFTER STATEMENT`:** Once all rows in the statement have settled, iterates over each affected `course_id`, compares `COUNT(*)` of `'Active'` enrollments against `COURSES.max_students`, raises `-20103` (`c_err_course_full`) if any course exceeds capacity, and clears `g_affected_courses` in both normal and exception handlers so state never leaks across statements.

---

## 4. Cascading Trigger Execution & Execution Order

When a student's status transitions from `'Active'` to `'Inactive'`, `'Suspended'`, or `'Graduated'`, the following chain executes automatically:
1. `TRG_STUDENTS_VALIDATE` (`BEFORE UPDATE` on `STUDENTS`) normalizes fields and validates the new status.
2. `TRG_STUDENTS_STATUS_CASCADE` (`AFTER UPDATE OF status` on `STUDENTS`) updates all `'Active'` rows for that `student_id` in `ENROLLMENTS` to `'Dropped'`.
3. That internal `UPDATE` on `ENROLLMENTS` fires `TRG_ENROLLMENTS_MAINTENANCE` (`BEFORE STATEMENT`), `TRG_ENROLLMENTS_AUDIT` (`AFTER EACH ROW`, logging `'U'` rows with `old_status = 'Active'` and `new_status = 'Dropped'`), and `TRG_ENROLLMENTS_CAPACITY` (`COMPOUND`, confirming active seat counts remain valid).

---

## 5. Phase-by-Phase Execution Evidence

### Phase 0: Audit Infrastructure & Baseline Diagnostics (`01_setup_and_baseline.sql`)
- Verified `ENROLLMENT_AUDIT` table and `ENROLLMENT_AUDIT_SEQ` sequence creation.
- Baseline 1 identified **13 legacy grade mismatches** prior to trigger enforcement; Baseline 2 and Baseline 3 returned 0 rows.

![Audit Table](screenshots/phase0_01_audit_table.png)
![Audit Sequence](screenshots/phase0_02_audit_seq.png)
![Baseline Grade Mismatches](screenshots/phase0_03_grade_mismatches.png)
![Baseline Capacity Check](screenshots/phase0_04_capacity_check.png)
![Baseline Student Formatting](screenshots/phase0_05_student_format.png)

### Phase 1: Support Package (`02_trg_support_pkg.sql`)
- Compiled `TRG_SUPPORT_PKG` specification and body (`VALID`) and verified `-20103`, `-20109`, maintenance mode toggles, and `REG_UTIL_PKG` integration.

![Support Package Valid](screenshots/phase1_01_pkg_valid.png)
![Support Package Verification](screenshots/phase1_02_pkg_tests.png)

### Phase 2: Row-Level `BEFORE` Validation Triggers (`03_validation_triggers.sql`)
- Compiled and enabled `TRG_STUDENTS_VALIDATE`, `TRG_ENROLLMENTS_BEFORE_INSERT`, `TRG_ENROLLMENTS_SCORE`, and `TRG_COURSES_PROTECT`.

![Phase 2 Triggers](screenshots/phase2_01_before_triggers.png)

### Phase 3: Audit, Cascade & Statement-Level Triggers (`04_audit_cascade_triggers.sql`)
- Compiled and enabled `TRG_ENROLLMENTS_AUDIT`, `TRG_STUDENTS_STATUS_CASCADE`, and `TRG_ENROLLMENTS_MAINTENANCE`.

![Phase 3 Triggers](screenshots/phase3_01_after_stmt_triggers.png)

### Phase 4: Compound Trigger for Capacity Enforcement (`05_capacity_compound_trg.sql`)
- Verified `TRG_ENROLLMENTS_CAPACITY` (`COMPOUND`, `ENABLED`) inserted 26 rows in a single statement up to `CS101`'s capacity of 35 without `ORA-04091`, and rejected the 36th row with `SQLCODE = -20103`.

![Compound Trigger Status](screenshots/phase4_01_compound_trigger.png)
![Multi-Row Capacity Verification](screenshots/phase4_02_no_mutating_error.png)

### Phase 5: Automated Test Suite & Trigger Management (`06_trigger_test_suite.sql`, `07_trigger_management.sql`)
- All 12 test assertions across rules `R1`–`R11` passed (`PASSED = 12 | FAILED = 0`).
- Confirmed all 8 triggers are `ENABLED` and post-cleanup baseline queries return `0 rows`.

![Automated Test Suite](screenshots/phase5_01_test_suite.png)
![All 8 Triggers Enabled](screenshots/phase5_02_all_8_triggers.png)
![After Cleanup Baseline Check](screenshots/phase5_03_after_cleanup_baselines.png)
