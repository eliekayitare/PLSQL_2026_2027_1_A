# Registrar Module 2.0 — PL/SQL Packages

**Course:** INSY 8311 – Database Development with PL/SQL  
**Assignment:** Assignment 5 (Project)  
**Author:** AHISHAKIYE Levis  
**Student ID:** 27972  
**Branch:** `27972_levis_ahishakiye_assignment5`  
**Database Environment:** Oracle Database XE (`XEPDB1`), user `lecturer`  

---

## 1. Project Overview

Registrar Module 2.0 refactors the standalone functions and procedures from Assignment 4 into four modular PL/SQL packages. By grouping related routines, centralizing business rule constants, encapsulating internal helper logic, and maintaining session-level activity counters in memory, the module satisfies the AUCA IT department's requirements before wider deployment to the Finance Office.

### Repository Structure (`Assignment5/`)

| File | Phase | Description |
| :--- | :--- | :--- |
| `01_setup_and_baseline.sql` | Phase 0 | Verifies/creates `REGISTRAR_LOG` and `REGISTRAR_LOG_SEQ`; runs plain SQL baselines for tuition (students `1001`–`1010`), Computer Science grade distribution, and existing standalone objects. |
| `02_reg_constants_pkg.sql` | Phase 1 | Specification-only package defining all fixed business constants (`R4`–`R8`, `R10`). |
| `03_reg_util_pkg.sql` | Phase 2 | Read-only helper functions (`letter_grade`, `round_score`, `format_rwf`) and overloaded routines (`student_name`, `seats_left`) usable directly in SQL `SELECT` queries. |
| `04_registrar_pkg.sql` | Phase 3 | Core transactional procedures (`enroll_student` overloaded, `record_score`, `recalculate_gpa`), private validation/logging (`can_enroll`, `log_action`), session counters, and package initialization block. |
| `05_report_pkg.sql` | Phase 4 | Tuition calculation functions (`tuition_for_credits`, `tuition_for_student`) and formatted `DBMS_OUTPUT` reports (`student_transcript`, `course_report`). |
| `06_integration_test.sql` | Phase 5.1 | Single-transaction integration test suite (`P1`–`P15`) verifying all business rules, session state persistence across `ROLLBACK`, and encapsulation (`PLS-00302`). |
| `07_package_management.sql` | Phase 5.2 | DBA maintenance script inspecting `USER_OBJECTS`, `USER_SOURCE`, and `USER_DEPENDENCIES`, recompiling `registrar_pkg` body, and safely dropping retired Assignment 4 standalone objects. |
| `README.md` | Documentation | Architecture overview, design justifications, verification summary, and answers to Phases 1, 3, and 5 questions. |
| `27972_levis_ahishakiye_assignment5.pdf` | Report | Complete source listings, execution screenshots, and test verification table. |

---

## 2. Package Architecture & Dependencies

### Dependency Hierarchy

Verified via `USER_DEPENDENCIES` in `07_package_management.sql`:

```text
                  ┌───────────────────────┐
                  │   reg_constants_pkg   │ (Specification only)
                  └───────────┬───────────┘
                              │
              ┌───────────────┼───────────────┐
              ▼               │               ▼
      ┌───────────────┐       │       ┌───────────────┐
      │ reg_util_pkg  │◄──────┼───────│  report_pkg   │
      └───────┬───────┘       │       └───────────────┘
              │               ▼               ▲
              │       ┌───────────────┐       │
              └──────►│ registrar_pkg │───────┘ (Shares reg_util_pkg & reg_constants_pkg)
                      └───────────────┘
```

* **`reg_constants_pkg`** has no dependencies on other packages.
* **`reg_util_pkg`** (body) depends on `reg_constants_pkg` (for grade boundaries `c_grade_*`, rounding step `c_score_step`, and active status `c_enrollment_active`).
* **`registrar_pkg`** (body) depends on both `reg_constants_pkg` and `reg_util_pkg` (`seats_left`, `student_name`, `round_score`, `letter_grade`).
* **`report_pkg`** (body) depends on both `reg_constants_pkg` (`c_tuition_per_credit`, `c_enrollment_active`) and `reg_util_pkg` (`student_name`, `letter_grade`, `seats_left`, `format_rwf`).

---

## 3. Public vs. Private Elements & Justification

Every package specification exposes **only** what external callers (SQL queries, tests, or administrative scripts) need. All internal state, validation rules, and audit-writing routines are hidden in the package bodies.

### `reg_constants_pkg` (Specification Only)
* **Public Constants:** `c_grade_a_min`..`c_grade_d_min`, `c_pass_mark`, `c_score_min`, `c_score_max`, `c_score_step`, `c_gpa_divisor`, `c_gpa_max`, `c_gpa_decimals`, `c_min_gpa_500`, `c_restricted_level`, `c_tuition_per_credit`, `c_student_active`, `c_enrollment_active`, `c_act_enroll`, `c_act_enroll_rejected`, `c_act_score`, `c_act_score_rejected`, `c_act_gpa_update`.
* **Private Elements:** None (no body required).

### `reg_util_pkg`
* **Public Functions:**
  * `letter_grade(p_score)`
  * `round_score(p_score)`
  * `student_name(p_student_id)` & `student_name(p_first_name, p_last_name)` *(overloaded)*
  * `seats_left(p_course_id)` & `seats_left(p_course_code)` *(overloaded; code version delegates to ID version)*
  * `format_rwf(p_amount)`
* **Private Elements:** None. Every helper function is pure (performs no DML) so it can be called directly in SQL `SELECT` statements.

### `registrar_pkg`
* **Public Procedures:**
  * `enroll_student(p_student_id, p_course_id, p_message)` & `enroll_student(p_student_id, p_course_code, p_message)` *(overloaded; code version resolves `course_id` and delegates to ID version)*
  * `record_score(p_enrollment_id, p_score, p_message)`
  * `recalculate_gpa(p_student_id, p_old_gpa, p_new_gpa)`
  * `print_session_summary`
  * `reset_session`
* **Private Elements (Body Only) & Justification:**
  * `can_enroll(p_student_id, p_course_id)` *(Function)*: Encapsulates the exact business rule check order (`R1`–`R4`). Keeping it private prevents external callers from bypassing enrollment logging or misinterpreting eligibility checks. Verified in test `P14`, which raises `PLS-00302: component 'CAN_ENROLL' must be declared`.
  * `log_action(p_action, p_student_id, p_course_id, p_details)` *(Procedure)*: Centralizes inserts into `REGISTRAR_LOG` (`R8`). Hiding it prevents unauthorized or forged audit entries from outside the package.
  * `g_start_time`, `g_semester`, `g_enrolled`, `g_enr_rejected`, `g_scores_saved`, `g_scores_rejected`, `g_gpa_updated` *(Package State Variables)*: Kept private so external callers cannot tamper with session audit counters; users can only view them via `print_session_summary` or clear them via `reset_session`.
  * `c_ok` *(Private Constant)*: Internal sentinel `'OK'` shared between `can_enroll` and `enroll_student` that external programs do not need to know about.

### `report_pkg`
* **Public Routines:**
  * `tuition_for_credits(p_credits)` *(Function)*
  * `tuition_for_student(p_student_id)` *(Function; calls `tuition_for_credits`)*
  * `student_transcript(p_student_id)` *(Procedure)*
  * `course_report(p_department DEFAULT NULL)` *(Procedure; uses an explicit outer cursor and parameterized inner cursor)*
* **Private Elements:** None.

---

## 4. Answers to Assignment Questions

### Question 1 (Phase 1): Why does `reg_constants_pkg` have no body, and what would have to be recompiled if the tuition rate changed next year?
* **Why there is no body:** A PL/SQL package body is only required when the package specification declares subprograms (procedures or functions) that need executable implementation, or when the package requires an executable initialization block. Because `reg_constants_pkg` contains only public `CONSTANT` declarations whose values are assigned directly in the specification, there is nothing to implement in a body.
* **What must be recompiled if `c_tuition_per_credit` changes:**
  1. `reg_constants_pkg` specification itself must be recompiled (`CREATE OR REPLACE PACKAGE reg_constants_pkg ...`).
  2. Because the constant value is stored in the specification, Oracle automatically marks all dependent objects that reference `reg_constants_pkg` as `INVALID`—specifically the **package bodies** of `reg_util_pkg`, `registrar_pkg`, and `report_pkg` (as shown in `USER_DEPENDENCIES`). Their specifications remain `VALID` because they do not reference `reg_constants_pkg` in their public headers, so only their bodies need recompilation (either explicitly via `ALTER PACKAGE ... COMPILE BODY` or automatically upon their next call).

### Question 2 (Phase 3): When does the initialization section run, and what did you observe when you called the package a second time in the same session and then again in a new session?
* **When it runs:** A package's initialization section (`BEGIN ... END;` at the bottom of the package body) executes **automatically once per database session**, the very first time any element of that package is referenced in that session.
* **Observations during testing:**
  1. **First call in a session:** During `06_integration_test.sql`, calling `registrar_pkg.reset_session` triggered the initialization block, which recorded `g_start_time := SYSTIMESTAMP`, queried `MAX(semester)` from `COURSES`, and printed `registrar_pkg loaded for Fall 2024`.
  2. **Second call in the same session:** Subsequent calls (`enroll_student`, `record_score`, `recalculate_gpa`, `print_session_summary`) did **not** re-run the initialization block—the banner did not print again, `g_start_time` remained `2026-11-29 21:40:43`, and the session counters continued accumulating.
  3. **New database session:** Opening a new SQL Developer worksheet/session and calling `registrar_pkg` executed the initialization section again, printing `registrar_pkg loaded for Fall 2024` and initializing a fresh set of counters starting at `0`.

### Question 3 (Phase 5.1): After the `ROLLBACK`, run `print_session_summary` again (before `reset_session`). Explain why the counters did or did not go back to their earlier values.
* **Observation:** After executing `ROLLBACK` in `06_integration_test.sql`, the database tables returned to their original state (`75` rows in `ENROLLMENTS` and `0` test rows in `REGISTRAR_LOG`), **but** `print_session_summary` still displayed:
  * `Enrolled: 1`, `Rejected: 5`, `Scores saved: 1`, `Scores rejected: 1`, `GPA updates: 1`.
* **Explanation:** `COMMIT` and `ROLLBACK` are SQL transaction control statements that only govern changes made to **database tables** (undoing the `INSERT` into `ENROLLMENTS`, the `UPDATE` to `STUDENTS`/`ENROLLMENTS`, and the `INSERT`s into `REGISTRAR_LOG`). Package variables (`g_enrolled`, `g_enr_rejected`, etc.) reside in **UGA (User Global Area) session memory**, which is independent of database transaction boundaries. Therefore, rolling back a database transaction does not revert in-memory PL/SQL package state; the counters only reset when `registrar_pkg.reset_session` is explicitly called or when the session ends.

### Question 4 (Phase 5.2): Explain why changing a package body does not force the objects that call the package to be recompiled, while changing its specification can.
* **Why changing a package body does not invalidate callers:** The package specification acts as the public contract (interface) between the package and external programs. External callers compile against the specification's signatures, parameter types, and public declarations—they have no visibility into the body. Updating implementation details inside the body (and running `ALTER PACKAGE ... COMPILE BODY`) leaves the specification untouched, so dependent objects remain `VALID` and do not need recompilation.
* **Why changing a package specification can invalidate callers:** Changing the specification alters the public contract (for example, changing a procedure's parameter list, return type, or constant value). Because dependent packages and standalone subprograms were compiled against the previous specification signature, Oracle marks them `INVALID` so they must be recompiled and verified against the new interface before executing.

---

## 5. Verification & Lessons Learned

### Key Verification Results
* **Baseline Consistency:** `report_pkg.tuition_for_student` for students `1001`–`1010` matched the Phase 0 plain SQL baseline (`1001`: `RWF 2,100,000`; `1010`: `RWF 1,050,000`). Similarly, `report_pkg.course_report('Computer Science')` matched the Phase 0 `CASE` grade distribution across all 10 CS courses.
* **Integration Test (`06_integration_test.sql`):** All 15 test cases (`P1`–`P15`) passed, confirming business rules `R1`–`R10`, overloaded routine resolution, private encapsulation (`PLS-00302`), and clean transaction rollback (`75` enrollments, `0` log rows).
* **Clean Retirement (`07_package_management.sql`):** Verified via `USER_DEPENDENCIES` that zero packages referenced the 12 old Assignment 4 standalone routines (`FN_*` and `PR_*`), dropped all 12 objects cleanly, and confirmed all 7 package objects (`REG_CONSTANTS_PKG` spec, plus specs and bodies for `REG_UTIL_PKG`, `REGISTRAR_PKG`, and `REPORT_PKG`) remained `VALID`.

### Lessons Learned & Challenges Faced
* **Avoiding Duplicated Logic with Overloading:** Instead of writing two separate implementations for `seats_left(p_course_code)` and `enroll_student(p_student_id, p_course_code, p_message)`, having the `VARCHAR2` overload resolve `course_id` and delegate to the `NUMBER` overload ensured that capacity calculations and enrollment validation (`R1`–`R4`) exist in only one place.
* **Testing Compile-Time Encapsulation in a Single Script:** A direct call to `registrar_pkg.can_enroll` inside a static PL/SQL block causes the entire block to fail at compile time with `PLS-00302`, halting script execution. Wrapping the test call inside `EXECUTE IMMEDIATE` in `P14` allowed us to capture and display the exact `ORA-06550` / `PLS-00302` error while allowing the rest of the integration test script to complete and execute `ROLLBACK`.
* **Safe Cursor Cleanup:** In `report_pkg.course_report`, adding an `EXCEPTION` handler that checks `IF c_courses%ISOPEN THEN CLOSE c_courses; END IF;` guarantees the explicit outer cursor is never leaked in session memory if an unexpected error occurs mid-loop.