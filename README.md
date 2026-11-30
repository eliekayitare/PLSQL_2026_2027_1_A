# Adventist University of Central Africa

**Course Code and Name:** INSY 8311 – Database Development with PL/SQL  
**Name:** Eric Kayihura  
**ID:** 29719  

---

## Script Execution Order

Run the SQL scripts sequentially in Oracle SQL Developer using **Run Script (`F5`)**:

1. **`01_setup_and_baseline.sql`** — Phase 0: Conditional `REGISTRAR_LOG` setup and SQL baseline queries.
2. **`02_reg_constants_pkg.sql`** — Phase 1: Specification-only constants package `reg_constants_pkg`.
3. **`03_reg_util_pkg.sql`** — Phase 2: Shared read-only utility package `reg_util_pkg` with overloaded functions.
4. **`04_registrar_pkg.sql`** — Phase 3: Transactional package `registrar_pkg` with private routines, session counters, and initialization.
5. **`05_report_pkg.sql`** — Phase 4: Tuition calculation and cursor-based reporting package `report_pkg`.
6. **`06_integration_test.sql`** — Phase 5.1: End-to-end integration tests (`P1`–`P15`) and `ROLLBACK` verification.
7. **`07_package_management.sql`** — Phase 5.2: DBA dependency checks, body recompilation, and standalone object retirement.

---

## How the Four Packages Depend on Each Other

1. **`reg_constants_pkg` (Foundation Layer):** Depends on no other packages; stores every fixed threshold, rate, status string, and log action name once.
2. **`reg_util_pkg` (Utility Layer):** Depends on `reg_constants_pkg` for letter-grade boundaries (`c_grade_a_min`–`c_grade_d_min`), half-point rounding (`c_round_step`), and active status filtering (`c_status_active`).
3. **`registrar_pkg` (Core Transaction Layer):** Depends on both `reg_constants_pkg` (score limits, GPA divisor/max, 500-level prerequisite, active status, and audit log action names) and `reg_util_pkg` (`student_name`, `seats_left`, `round_score`, `letter_grade`).
4. **`report_pkg` (Reporting & Finance Layer):** Depends on both `reg_constants_pkg` (`c_tuition_per_credit`, `c_status_active`) and `reg_util_pkg` (`student_name`, `letter_grade`, `seats_left`, `format_rwf`).

---

## Public vs. Private Elements and Justification

1. **`reg_constants_pkg`:** All 19 constants (`c_grade_a_min` through `c_log_gpa_update`) are **public** so all downstream packages share a single source of truth without hardcoding business rules.
2. **`reg_util_pkg`:** All 7 functions (`letter_grade`, `round_score`, both `student_name` overloads, both `seats_left` overloads, and `format_rwf`) are **public** and side-effect free so both PL/SQL routines and SQL `SELECT` statements can call them.
3. **`registrar_pkg` (Public):** `enroll_student` (2 overloads), `record_score`, `recalculate_gpa`, `print_session_summary`, and `reset_session` are **public** because external staff workflows and test scripts execute these operations.
4. **`registrar_pkg` (Private):**
   * `can_enroll` is **private** in the package body so external callers cannot call it directly or bypass enrollment workflow logging.
   * `log_action` is **private** in the package body so unauthorized callers cannot write fabricated audit entries into `REGISTRAR_LOG`.
   * Session state variables (`v_session_start`, `v_current_semester`, `v_enrolled_cnt`, `v_rejected_cnt`, `v_scores_saved_cnt`, `v_scores_rejected_cnt`, `v_gpa_updated_cnt`) are **private** so counters can only change through validated procedures or `reset_session`.
5. **`report_pkg`:** `tuition_for_credits`, `tuition_for_student`, `student_transcript`, and `course_report` are **public** so Finance and Registrar users can calculate tuition and print reports.

---

## Lessons Learned

1. **Centralizing Constants:** Separating fixed rule values into `reg_constants_pkg` eliminates repeated literals (`25`, `150000`, `'Active'`) across procedures and makes policy updates straightforward.
2. **Encapsulation with Package Bodies:** Moving `can_enroll` and `log_action` into the `registrar_pkg` body enforces strict access control, verified by the `PLS-00302` error when invoked externally.
3. **Subprogram Overloading:** Overloading `student_name`, `seats_left`, and `enroll_student` provides flexible interfaces while delegating to a single core implementation to avoid duplicated logic.
4. **Package Session State & Initialization:** Package variables persist in session PGA memory across calls independently of database `ROLLBACK`, and the initialization block executes automatically once per session upon first reference.
5. **SQL vs. PL/SQL Scope & DBA Management:** Plain SQL queries cannot directly reference PL/SQL package constants without wrapper functions, and `USER_OBJECTS` / `USER_DEPENDENCIES` allow safe retirement of legacy standalone routines.

---

## Challenges Faced

1. **Baseline Query Column Mismatch (`ORA-00904` & `ORA-01722`):** Joining `COURSES` to `DEPARTMENTS` in Phase 0 failed because `COURSES.department` stores the department name as text rather than a numeric foreign key; resolved by filtering directly on `UPPER(c.department) = 'COMPUTER SCIENCE'`.
2. **Package Constant in Plain SQL (`ORA-06553: PLS-221`):** Referencing `reg_constants_pkg.c_tuition_per_credit` inside the Phase 2 verification `SELECT` failed because SQL cannot read PL/SQL package variables directly; resolved by passing a numeric value in the test `SELECT` and exposing `report_pkg.tuition_for_credits` in Phase 4.
3. **Rule Priority and Transaction Control:** Ordering checks inside `can_enroll` strictly from `STUDENT NOT FOUND` through `GPA TOO LOW` while keeping `COMMIT` and `ROLLBACK` out of every packaged routine so the caller controls transactions (**Rule R9**).
4. **Testing Private Encapsulation (`P14`):** Temporarily uncommenting `registrar_pkg.can_enroll(1010, 103)` to capture the `PLS-00302` screenshot and commenting it back out afterward so `06_integration_test.sql` executes cleanly.

---

## Answers to README Questions (Phases 1, 3, and 5)

### Phase 1 — README Question 1
1. **Why `reg_constants_pkg` has no body:** A PL/SQL package body is required only when subprograms declared in the specification need executable implementations or when a private initialization block is used. Because `reg_constants_pkg` declares only public `CONSTANT` items initialized in the specification, no body is needed.
2. **What would have to be recompiled if the tuition rate changed next year:** Changing `c_tuition_per_credit` modifies the `reg_constants_pkg` specification, which invalidates dependent objects that reference it (`report_pkg`). `reg_constants_pkg` compiles when updated, and `report_pkg` must be recompiled (explicitly via `ALTER PACKAGE report_pkg COMPILE` or automatically on its next invocation) to use the updated tuition rate.

### Phase 3 — README Question 2
1. **When the initialization section runs:** The `BEGIN ... END registrar_pkg;` initialization block runs automatically once per database session the very first time any public routine or variable in `registrar_pkg` is referenced (or after the package is recompiled).
2. **Observation on a second call in the same session vs. a new session:** Calling `registrar_pkg` a second time in the same session did **not** re-run the initialization block (`registrar_pkg loaded for ...` did not print again), and the session timestamp and counters persisted. Opening a new session/connection triggered the initialization block once, printed `registrar_pkg loaded for [semester]`, captured a new start time, and initialized all counters to `0`.

### Phase 5 — README Question 3
1. **Why session counters did not revert after `ROLLBACK`:** Running `registrar_pkg.print_session_summary` after `ROLLBACK` (before `reset_session`) showed the counters unchanged (`Enrolled: 1, Rejected: 5, Scores saved: 1, Scores rejected: 1, GPA updates: 1`). `ROLLBACK` only undoes uncommitted table DML (`ENROLLMENTS`, `STUDENTS`, `REGISTRAR_LOG`), whereas PL/SQL package variables reside in non-transactional session PGA memory and remain intact until `reset_session` is called or the session closes.

### Phase 5 — README Question 4
1. **Why changing a package body does not force callers to recompile while changing a specification can:** Dependent objects (`registrar_pkg` and `report_pkg`) compile against the **package specification** (the public contract of signatures, parameter modes/types, and constants), not the private implementation in the package body. Recompiling only a package body leaves the public interface unchanged so callers stay `VALID`, whereas altering a package specification changes the public interface and marks dependent objects `INVALID` until they are recompiled.