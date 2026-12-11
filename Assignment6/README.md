# INSY 8311 – Assignment 6: Guarding the Registrar Data with Triggers

--Name:Cadeau Fabrice Kelly
--ID: 20252SEN042


Assignment6/
├── 01_setup_and_baseline.sql
├── 02_trg_support_pkg.sql
├── 03_validation_triggers.sql
├── 04_audit_cascade_triggers.sql
├── 05_report_pkg_audit.sql
├── 06_go_live_test.sql
├── 07_trigger_management.sql
├── README.md
└── 20252SEN042_cadeau_fabrice_kelly_assignment6.pdf
```

---

## 2. Phase 0 Baseline Counts (Before Triggers)

Executed in `01_setup_and_baseline.sql` 

| Baseline Check | Query Description | Rows Returned |
| :--- | :--- | :--- |
| **Grade Mismatches** | Scored enrollments where stored `grade` does not match rule R5 | **71 rows** |
| **Capacity Check** | Courses where `Active` enrollments exceed `max_students` | **0 rows** |
| **Formatting Check** | Students with non-lowercase email or non-`INITCAP` names | **0 rows** |


---

## 3. How the Triggers Work Together & Firing Order on `INSERT` into `ENROLLMENTS`

- **Shared Package (`trg_support_pkg`):** Centralizes error codes (`-20101` to `-20109`), standardized `RAISE_APPLICATION_ERROR` formatting via `raise_error`, and the private session flag `g_maintenance_mode` controlled by `set_maintenance_mode` and `is_maintenance_mode` (`02.jpg`).
- **Validation Triggers (`03_validation_triggers.sql`):** Enforce row-level data hygiene and business constraints on `STUDENTS` (`R1`), `ENROLLMENTS` (`R2`, `R3`, `R5`, `R6`, `R11`), and `COURSES` (`R9`), reusing `reg_util_pkg.round_score` and `reg_util_pkg.letter_grade` from Assignment 5 (`03.jpg`).
- **Audit, Cascade & Statement Triggers (`04_audit_cascade_triggers.sql`):** Record every `ENROLLMENTS` change in `ENROLLMENT_AUDIT` (`R7`), automatically drop active enrollments when a student leaves `'Active'` status (`R8`), check course capacity across the full table (`R4`), and block DML during maintenance mode (`R10`) (`04.jpg`).

### Exact Execution Order for an `INSERT` on `ENROLLMENTS`
1. **`trg_enrollments_maintenance` (`BEFORE INSERT` – Statement-level):** Checks `trg_support_pkg.is_maintenance_mode` once before any row fires and immediately raises `-20108` if maintenance mode is active.
2. **`trg_enrollments_before_insert` (`BEFORE INSERT` – Row-level):** Populates default `enrollment_date` (`SYSDATE`) and `status` (`'Active'`), then validates that the student is `'Active'` (`-20102`) and meets the `3.0` GPA threshold for 500-level courses (`-20109`).
3. **`trg_enrollments_score` (`BEFORE INSERT OR UPDATE OF score, grade` – Row-level, `FOLLOWS trg_enrollments_before_insert`):** Validates `0 <= score <= 100` (`-20104`), rounds the score to the nearest `0.5`, and derives `:NEW.grade` automatically.
4. **`trg_enrollments_audit` (`AFTER INSERT OR UPDATE OR DELETE` – Row-level):** Inserts an `'I'` audit record into `ENROLLMENT_AUDIT` with `:NEW` values, `USER`, and `SYSTIMESTAMP`.
5. **`trg_enrollments_capacity` (`AFTER INSERT OR UPDATE OF status` – Statement-level):** Runs a `GROUP BY / HAVING` query after the statement completes to ensure no course has `COUNT(*) > max_students`; if exceeded, raises `-20103` and rolls back the entire statement (including the row insert and its audit entry).

---

## 4. Verification Screenshots (`02` – `06`)

- **Phase 1 (`02_trg_support_pkg.sql`):** ![Phase 1 Verification](02.jpg)
- **Phase 2 & 3 Triggers (`03_validation_triggers.sql` & `04_audit_cascade_triggers.sql`):** ![Phase 2 Triggers](03.jpg) ![Phase 3 Triggers](04.jpg)
- **Phase 4 Audit Report Package (`05_report_pkg_audit.sql`):** ![Phase 4 Report Package](05.jpg)
- **Phase 5 Go-Live Tests (`06_go_live_test.sql` – `G1` to `G12`):** ![Go-Live G1-G3](06a.jpg) ![Go-Live G4-G6](06b.jpg) ![Go-Live G7-G10](06c.jpg) ![Go-Live G10-G12](06d.jpg)

---

## 5. Required Design & Reflection Questions

### Question 1 (Phase 3): Mutating-Table Error (`ORA-04091`) on Row-Level Capacity Check
- **Screenshot:** *(Add screenshot of the temporary `ORA-04091` row-level capacity experiment here)*
- **What the error means:** When a row-level trigger on `ENROLLMENTS` queries `ENROLLMENTS` while a multi-row `INSERT ... SELECT` is still modifying that table, Oracle raises `ORA-04091: table LECTURER.ENROLLMENTS is mutating, trigger/function may not see it` because the table state is mid-change and inconsistent across rows.
- **Why the statement-level trigger solves it:** `trg_enrollments_capacity` runs `AFTER INSERT OR UPDATE OF status` at the **statement level**, after all rows of the DML statement have finished modifying `ENROLLMENTS`. At that point, the table is no longer mutating and `GROUP BY / HAVING` can safely count all active enrollments per course.

### Question 2 (Phase 5): `ALTER TRIGGER` DDL and Transaction Boundaries
- `ALTER TRIGGER` is a **DDL (Data Definition Language)** statement. In Oracle, every DDL statement issues an implicit `COMMIT` immediately before executing and another implicit `COMMIT` immediately after executing.
- If `ALTER TRIGGER` were placed inside `06_go_live_test.sql`, it would permanently commit the Go-Live test changes and prevent `ROLLBACK` from restoring the database to its original state. Keeping trigger enable/disable tests in `07_trigger_management.sql` ensures `06_go_live_test.sql` remains completely reversible.

### Question 3 (Phase 5): Redundant Checks in Assignment 5's `registrar_pkg`
- **Redundant checks:** The pre-insert validations inside `registrar_pkg` that verify student `'Active'` status (`R3`), available course seats (`R4`), and the `3.0` GPA requirement for 500-level courses (`R11`) now duplicate checks enforced at the database level by `trg_enrollments_before_insert` and `trg_enrollments_capacity`.
- **Decision (Keep vs. Remove):** **Keep them.** Keeping the checks in `registrar_pkg` provides early, user-friendly validation before attempting DML when users call the application API, while the database triggers guarantee absolute data integrity even when staff modify tables directly via SQL Developer.

---

## 6. Design Decisions, Challenges & Lessons Learned

- **Design Decisions:** Separated error message formatting and session state into `trg_support_pkg` so no trigger hardcodes error numbers or text; used `FOLLOWS` on `trg_enrollments_score` to guarantee deterministic firing order among row-level `BEFORE` triggers on `ENROLLMENTS`.
- **Challenges & Lessons Learned:** Designing around Oracle's mutating-table restriction (`ORA-04091`) highlighted the distinction between row-level data normalization/validation and statement-level aggregate rules. During Go-Live testing, I also saw that SQL Developer's `VARIABLE` command requires `VARCHAR2` rather than `TIMESTAMP` for bind variables, and that audit entries participate in the parent DML transaction and revert cleanly on `ROLLBACK`.