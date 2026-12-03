# Assignment 5: Registrar Module 2.0 – Packages

* **Student:** Atuheire Jean Fiacre (ID: 27391)

* **Course:** INSY 8311 – Database Development with PL/SQL

* **Branch:** `27391_atuheire_jean_fiacre_assignment5`

* **Folder:** `Assignment5/`

## 1. Overview & Repository Structure

This assignment reorganizes the standalone functions and procedures from Assignment 4 into four modular, cohesive PL/SQL packages inside `Assignment5/`:

* `01_setup_and_baseline.sql` — Verifies/creates `REGISTRAR_LOG` and `REGISTRAR_LOG_SEQ` and captures Phase 0 SQL baselines for tuition, Computer Science grade distributions, and existing schema subprograms.

* `02_reg_constants_pkg.sql` — Package specification holding all business-rule constants (`c_*`) for grade thresholds, score rounding, GPA calculation, 500-level GPA eligibility, tuition rate per credit, active status, and audit action codes.

* `03_reg_util_pkg.sql` — Pure helper functions (`letter_grade`, `round_score`, overloaded `student_name`, overloaded `seats_left`, and `format_rwf`) verified directly inside SQL `SELECT` statements.

* `04_registrar_pkg.sql` — Core transactional workflows (`enroll_student` overloaded by course ID and course code, `record_score`, `recalculate_gpa`), private validation/logging routines (`can_enroll`, `log_action`), private session state counters, `print_session_summary`, `reset_session`, and a one-time session initialization block.

* `05_report_pkg.sql` — Tuition calculation functions (`tuition_for_credits`, `tuition_for_student`) and formatted `DBMS_OUTPUT` reporting procedures (`student_transcript`, `course_report`).

* `06_integration_test.sql` — Single-transaction end-to-end test suite (`P1`–`P15`) verifying enrollment rules, overloading, score rounding, GPA updates, session counters, private encapsulation (`PLS-00302`), and transactional `ROLLBACK`.

* `07_package_management.sql` — DBA inspection of `USER_OBJECTS`, `USER_SOURCE`, and `USER_DEPENDENCIES`, package body recompilation, and cleanup of retired Assignment 4 standalone routines.

* `27391_atuheire_jean_fiacre_assignment5.pdf` — Final report containing package source code, execution outputs/screenshots, and the completed `P1`–`P15` test table.

## 2. Package Dependency Hierarchy

```
          reg_constants_pkg (Spec Only)
                 ▲             ▲
                 │             │
           reg_util_pkg        │
            ▲        ▲         │
            │        │         │
     registrar_pkg   report_pkg

```

* **`reg_constants_pkg`:** Independent foundation package (specification only) containing declarative constants.

* **`reg_util_pkg`:** Depends on `reg_constants_pkg` for grade bounds, rounding step, active status, and RWF tuition rate.

* **`registrar_pkg`:** Depends on `reg_constants_pkg` and `reg_util_pkg` for business constants, seat availability checks, score rounding, grade assignment, and student name formatting.

* **`report_pkg`:** Depends on `reg_constants_pkg` and `reg_util_pkg` for tuition calculation, active status filtering, seat counts, grade mapping, and currency formatting.

## 3. Public vs. Private Elements

### Public Interfaces (Specifications)

* **`reg_constants_pkg`:** Exposes `c_grade_a_min`, `c_grade_b_min`, `c_grade_c_min`, `c_grade_d_min`, `c_pass_mark`, `c_min_score`, `c_max_score`, `c_round_step`, `c_gpa_divisor`, `c_max_gpa`, `c_min_gpa_500`, `c_tuition_per_credit`, `c_status_active`, `c_act_enroll`, `c_act_enroll_rej`, `c_act_score`, `c_act_score_rej`, and `c_act_gpa_upd`.

* **`reg_util_pkg`:** Exposes `letter_grade`, `round_score`, `student_name(NUMBER)`, `student_name(VARCHAR2, VARCHAR2)`, `seats_left(NUMBER)`, `seats_left(VARCHAR2)`, and `format_rwf`.

* **`registrar_pkg`:** Exposes `enroll_student(NUMBER, NUMBER, OUT)`, `enroll_student(NUMBER, VARCHAR2, OUT)`, `record_score`, `recalculate_gpa`, `print_session_summary`, and `reset_session`.

* **`report_pkg`:** Exposes `tuition_for_credits`, `tuition_for_student`, `student_transcript`, and `course_report`.

### Private Elements (`registrar_pkg` Body)

* **`can_enroll`:** Kept private so external callers cannot invoke eligibility checks directly or bypass the strict rule order (`STUDENT NOT FOUND` $\rightarrow$ `STUDENT NOT ACTIVE` $\rightarrow$ `COURSE NOT FOUND` $\rightarrow$ `ALREADY ENROLLED` $\rightarrow$ `COURSE FULL` $\rightarrow$ `GPA TOO LOW`). Attempting to call `registrar_pkg.can_enroll` externally fails at compile time with `PLS-00302: component 'CAN_ENROLL' must be declared`.

* **`log_action`:** Kept private so audit rows in `REGISTRAR_LOG` are only written as part of validated registrar actions rather than arbitrary external inserts.

* **Session State Variables (`g_session_start`, `g_current_semester`, `g_enrolled_cnt`, `g_rejected_cnt`, `g_scores_saved_cnt`, `g_scores_rejected_cnt`, `g_gpa_updated_cnt`):** Kept private so external code cannot tamper with session metrics directly; callers inspect them via `print_session_summary` and reset them via `reset_session`.

## 4. Answers to Assignment Questions

### Question 1 (Phase 1 – `reg_constants_pkg`)

*Why does this package have no body, and what would have to be recompiled if the tuition rate changed next year?*

`reg_constants_pkg` has no package body because it contains only declarative `CONSTANT` items initialized directly in the specification, with no executable procedures, functions, or initialization code. If `c_tuition_per_credit` changes next year, modifying and recompiling `reg_constants_pkg` alters the specification; dependent package bodies that reference constants from `reg_constants_pkg` (such as `report_pkg` and `reg_util_pkg`) are marked `INVALID` and must be recompiled (either explicitly via `ALTER PACKAGE ... COMPILE BODY` or automatically by Oracle on their next invocation).

### Question 2 (Phase 3 – Initialization & Session State)

*When does the initialization section run, and what did you observe when you called the package a second time in the same session and then again in a new session?*

The initialization block at the bottom of `registrar_pkg` runs automatically once when the package is first referenced and instantiated in a database session, setting `g_session_start` to `SYSTIMESTAMP`, loading `g_current_semester`, and printing `registrar_pkg loaded for ...`. When `registrar_pkg` was called a second time in the same session, the initialization section did **not** run again and the existing session counters persisted. When opening a brand-new database session and calling `registrar_pkg`, Oracle instantiated a fresh session state and executed the initialization block again.

### Question 3 (Phase 5 – Counters After `ROLLBACK`)

*After the `ROLLBACK`, run `print_session_summary` again (before `reset_session`). Explain why the counters did or did not go back to their earlier values.*

After executing `ROLLBACK` at the end of `06_integration_test.sql`, the DML changes to `ENROLLMENTS` and `REGISTRAR_LOG` were completely undone, returning both tables to their pre-test row counts. However, `print_session_summary` showed that the counters in `registrar_pkg` **did not** go back to zero. This happens because PL/SQL package variables live in session memory (UGA/PGA) rather than database tables, and `ROLLBACK` only undoes transactional database changes recorded in undo segments—it never reverts in-memory PL/SQL variables.

### Question 4 (Phase 5 – Specification vs. Body Changes)

*Explain why changing a package body does not force the objects that call the package to be recompiled, while changing its specification can.*

The package specification defines the public contract (subprogram names, parameter modes/types, return types, and public constants) that external callers compile against. When only the package body changes, the public signature remains identical, so calling objects stay `VALID` (`ALTER PACKAGE registrar_pkg COMPILE BODY` left dependent objects valid). Conversely, changing a package specification modifies the public interface, which can invalidate dependent units that reference those declarations until they are recompiled.

## 5. Challenges Faced & Lessons Learned

* **Script Formatting vs. Markdown:** Keeping `.sql` scripts strictly free of Markdown syntax (```` ``` ````) avoided SQL\*Plus/SQL Developer syntax errors during batch script execution (`F5`).

* **SQL Developer Script Output Formatting:** Long `VARCHAR2` function outputs (`student_name`, `format_rwf`) wrapped across lines in script output until `SET LINESIZE 200` and `COLUMN ... FORMAT` directives were applied.

* **Retiring Standalone Objects Safely:** In `07_package_management.sql`, `USER_DEPENDENCIES` confirmed zero remaining references to standalone Assignment 4 routines, and handling `ORA-04043` cleanly accounted for standalone objects that had not been created in the schema.

* **Transaction Control Best Practices:** Keeping `COMMIT` and `ROLLBACK` out of packaged procedures allowed `06_integration_test.sql` to execute `P1`–`P14` inside one atomic test transaction and roll back cleanly at `P15`.