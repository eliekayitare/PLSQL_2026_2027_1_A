# Assignment 5: Registrar Module 2.0 (Packages)

**Student:** Cyubahiro Ivan  
**Student ID:** 28314  
**Branch:** `28314_cyubahiro_ivan_assignment5`

## 1. How the Module Is Organized

| File | Phase | Contents |
|---|---|---|
| `01_setup_and_baseline.sql` | 0 | `REGISTRAR_LOG` and three baseline queries |
| `02_reg_constants_pkg.sql` | 1 | `reg_constants_pkg` |
| `03_reg_util_pkg.sql` | 2 | `reg_util_pkg` |
| `04_registrar_pkg.sql` | 3 | `registrar_pkg` |
| `05_report_pkg.sql` | 4 | `report_pkg` |
| `06_integration_test.sql` | 5.1 | Integration test, ends with `ROLLBACK` |
| `07_package_management.sql` | 5.2 | Status, dependencies, recompilation, and retiring old objects |
| `28314_cyubahiro_ivan_assignment5.pdf` | - | Report containing code and screenshots |

Run the scripts in numeric order on a fresh database.

## 2. How the Four Packages Depend on Each Other

| Package | Uses |
|---|---|
| `reg_constants_pkg` | Nothing |
| `reg_util_pkg` | `reg_constants_pkg` |
| `registrar_pkg` | `reg_constants_pkg`, `reg_util_pkg` |
| `report_pkg` | `reg_constants_pkg`, `reg_util_pkg` |

## 3. Public and Private Elements, and Why

| Package | Public Elements | Private Elements | Why Private |
|---|---|---|---|
| `reg_constants_pkg` | All constants | None | N/A |
| `reg_util_pkg` | `letter_grade`, `round_score`, `student_name` (2), `seats_left` (2), `format_rwf` | None | N/A |
| `registrar_pkg` | `enroll_student` (2), `record_score`, `recalculate_gpa`, `print_session_summary`, `reset_session` | `can_enroll`, `log_action`, five session counters, `v_session_start`, `v_current_semester` | `can_enroll`: [Your reason]. `log_action`: [Your reason]. Session counters: [Your reason]. Session start and current semester variables: [Your reason]. |
| `report_pkg` | `tuition_for_student`, `tuition_for_credits`, `student_transcript`, `course_report` | None | N/A |

## 4. README Questions

### Question 1 (Phase 1)

A row-level trigger cannot query the table it is currently updating because the table is considered to be mutating during a multi-row `INSERT ... SELECT` statement. The statement-level trigger (`trg_enrollments_capacity`) solves this problem because it fires exactly once after the entire SQL statement has finished. At that point, the table is no longer mutating and can be safely queried.

### Question 2: Explain what it means that ALTER TRIGGER is a DDL statement, and why trigger management is kept out of the Go-Live test.

**Answer:**

In Oracle, DDL statements perform an implicit COMMIT before and after they execute. If `ALTER TRIGGER` is used inside the Go-Live test, it will permanently commit the test data, such as inserted students and enrollments, ruining the `ROLLBACK` at the end of the script. Therefore, trigger management is kept in a separate management script (`07_trigger_management.sql`).

### Question 3 (Phase 5)

The checks in `registrar_pkg.can_enroll` are now technically redundant for security.

### Question 4 (Phase 5): Trigger Firing Order

For an `INSERT` on `ENROLLMENTS`, the firing order is:

1. **`trg_enrollments_maintenance` (BEFORE STATEMENT):** Checks whether maintenance mode is active.
2. **`trg_enrollments_before_insert` (BEFORE ROW):** Validates student status and GPA, and fills in the default date and status.
3. **`trg_enrollments_score` (BEFORE ROW):** Validates and rounds the score, then sets the letter grade.
4. **`trg_enrollments_audit` (AFTER ROW):** Writes the new row to `ENROLLMENT_AUDIT`.
5. **`trg_enrollments_capacity` (AFTER STATEMENT):** Checks whether the course has exceeded its capacity. If it has, an error is raised and the entire statement is undone.

## 5. How I Tested

For every phase, I ran the scripts in order and verified that the output matched the expected behavior.

### Phase 0: Baseline

I ran the three baseline queries. I expected to find dirty data, including mismatches and formatting issues. I found 13 grade mismatches and 0 capacity or formatting issues.

### Phase 1: Support Package

I ran a test block calling `raise_error` and checked that `SQLCODE` matched the constants (-20103 and -20109). I also toggled maintenance mode on and off and confirmed that the Boolean value changed accordingly.

### Phase 2: Validation Triggers

I tested `trg_students_validate` by inserting dirty names and email addresses to confirm that they were automatically cleaned.

### Phase 3: Audit and Cascade

I deliberately created a bad row-level trigger to test course capacity and confirmed the ORA-04091 mutating table error. I then replaced it with the correct statement-level trigger. I also tested the cascade trigger by suspending a student and confirming that their enrollments were dropped.

### Phase 4: Audit Report

I ran `report_pkg.audit_report` without performing any DML operations to verify that it compiled successfully and printed an empty report cleanly.

### Phase 5: Go-Live Test

I ran the full `06_go_live_test.sql` script (Tests P1 to P18). All tests passed as expected. For example:

- G1 recalculated 71 grades.
- G7 cascaded 1 enrollment.
- G17 showed 1 INSERT and 73 UPDATE operations.

I also ran the extra `07_trigger_management.sql` script and confirmed that I could disable the audit trigger, update a row without generating an audit record, and successfully re-enable the trigger.

## 6. Lessons Learned

I learned how to use `RAISE_APPLICATION_ERROR` through a central support package (`trg_support_pkg`) to produce clean and consistent error messages, such as -20103, instead of allowing raw Oracle errors to appear.

## 7. Challenges Faced

### ORA-04091 Mutating Table Error

I initially tried to check course capacity in a row-level BEFORE INSERT trigger using an `INSERT ... SELECT` statement. This failed because the trigger was attempting to read the same table it was modifying. I solved this by moving the capacity-checking logic to an AFTER STATEMENT trigger.

### Maintenance Mode Session State

I initially thought maintenance mode would be global, but I learned that package variables are session-specific. If one session turns on maintenance mode, other sessions cannot see that change. I addressed this by documenting the behavior.

### Dirty Data in the Database

The baseline contained 13 mismatched grades. I had to be careful during testing because a rollback in the Go-Live test would revert the fixes. I used the Go-Live script to update all scores and explicitly verified that the grade corrections worked before the final rollback.

### Compilation Order

I learned that `reg_constants_pkg` and `reg_util_pkg` from Assignment 5 must exist and be valid before the Assignment 6 triggers can compile because those triggers depend on them.
