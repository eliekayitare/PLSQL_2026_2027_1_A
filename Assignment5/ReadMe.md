# Assignment 5 — Registrar Module 2.0

* **Student Name:** Cyomoro Kenny Ruzigana
* **Student ID:** 29323
* **Git Branch:** `29323_cyomoro_kenny_ruzigana_assignment5`
* **Environment:** Oracle Database XE 21c (Docker), Schema `LECTURER`, Service `XEPDB1`

---

## Overview

This project refactors **Registrar Module 2.0** into four modular PL/SQL packages with centralized constants, shared utility functions, encapsulated transactional logic, and reporting tools, supported by an automated integration test suite and a package management script.

### Repository Structure

| File | Phase | Description |
| :--- | :---: | :--- |
| `01_setup_and_baseline.sql` | Phase 0 | Idempotent creation of `REGISTRAR_LOG` and `REGISTRAR_LOG_SEQ`, plus baseline queries for tuition, grade distribution, and schema objects. |
| `02_reg_constants_pkg.sql` | Phase 1 | Package specification defining all system constants (grade boundaries, GPA weights, tuition rates, status labels, log action codes). |
| `03_reg_util_pkg.sql` | Phase 2 | Stateless SQL-callable helper functions (`letter_grade`, `round_score`, overloaded `student_name` & `seats_left`, `format_rwf`). |
| `04_registrar_pkg.sql` | Phase 3 | Core enrollment and grading workflows, session state tracking, and private validation/audit helpers. |
| `05_report_pkg.sql` | Phase 4 | Read-only tuition calculations, student transcripts, and department course reports. |
| `06_integration_test.sql` | Phase 5 | End-to-end verification suite (`P1`–`P15`) executed inside a single rolled-back transaction. |
| `07_package_management.sql` | Phase 5 | Data dictionary checks, package body recompilation test, and cleanup of legacy standalone objects. |

---

## Prerequisites & How to Run

### Prerequisites
* Access to Oracle XE 21c (`XEPDB1`) logged in as schema `LECTURER` with the base university tables (`STUDENTS`, `COURSES`, `ENROLLMENTS`, etc.) populated.
* SQL\*Plus or Oracle SQL Developer with `SERVEROUTPUT` enabled (`SET SERVEROUTPUT ON`).

### Execution Order
On a fresh database, execute the scripts sequentially:

```sql
SET SERVEROUTPUT ON;

@01_setup_and_baseline.sql
@02_reg_constants_pkg.sql
@03_reg_util_pkg.sql
@04_registrar_pkg.sql
@05_report_pkg.sql
@06_integration_test.sql
@07_package_management.sql
```

---

## Architecture & Package Dependencies

```text
      reg_constants_pkg
              ▲
              │
     ┌────────┴────────┐
     │                 │
reg_util_pkg ──► registrar_pkg
     │
     └─────────► report_pkg
```

* **`reg_constants_pkg` (Specification Only):** Acts as the single source of truth for all business rules and literals; referenced by all three dependent packages.
* **`reg_util_pkg`:** Provides reusable formatting, grading, and lookup functions used by both `registrar_pkg` and `report_pkg`.
* **`registrar_pkg` & `report_pkg`:** Completely decoupled from one another—neither package depends on or invokes the other.

---

## Encapsulation: Public vs. Private Design

| Package | Public Interface | Private Implementation |
| :--- | :--- | :--- |
| **`reg_constants_pkg`** | All `c_*` constants | *None (spec-only package)* |
| **`reg_util_pkg`** | `letter_grade`, `round_score`, `student_name` (×2), `seats_left` (×2), `format_rwf` | *None* |
| **`registrar_pkg`** | `enroll_student` (×2), `record_score`, `recalculate_gpa`, `print_session_summary`, `reset_session` | `can_enroll`, `log_action`, 5 session counters, `g_session_start`, `g_semester` |
| **`report_pkg`** | `tuition_for_student`, `tuition_for_credits`, `student_transcript`, `course_report` | *None* |

### Rationale for Private Members
1. **Preventing State & Audit Bypass (`can_enroll` & `log_action`):** `can_enroll` is only meaningful as a pre-check inside `enroll_student`, and `log_action` records audit trails for completed actions. Exposing either publicly would allow callers to write log entries or run eligibility checks out of sync with the session counters.
2. **Protecting Session State (`g_*` variables & counters):** Internal counters (`g_enrolled`, `g_rejected`, etc.) and session metadata (`g_session_start`, `g_semester`) must only be mutated by controlled package procedures or reset explicitly via `reset_session`.
3. **Compile-Time Enforcement:** Test `P14` verifies encapsulation—attempting to invoke `registrar_pkg.can_enroll` externally fails compilation with `PLS-00302: component 'CAN_ENROLL' must be declared`.

---

## Key PL/SQL Design Concepts

### 1. Subprogram Overloading
* `reg_util_pkg.student_name(p_student_id NUMBER)` vs. `student_name(p_first VARCHAR2, p_last VARCHAR2)`
* `reg_util_pkg.seats_left(p_course_id NUMBER)` vs. `seats_left(p_course_code VARCHAR2)`
* `registrar_pkg.enroll_student` (by `course_id NUMBER` vs. by `course_code VARCHAR2`)

Oracle resolves overloaded calls using **parameter count and parameter datatype families**, not parameter names. Defining two overloads with identical signatures (e.g., two functions each taking a single `NUMBER`) is illegal and raises `PLS-00307`.

### 2. Session State vs. Transaction Control (`ROLLBACK`)
* **No `COMMIT`/`ROLLBACK` inside packages:** All four packages omit transaction control statements so callers manage transaction boundaries (verified by inspecting all package bodies; `06_integration_test.sql` holds the sole `ROLLBACK`).
* **Why `ROLLBACK` does not reset counters:** Package variables reside in session memory (PGA), not in database tables. Rolling back DML changes restores table rows (`STUDENTS`, `ENROLLMENTS`, `REGISTRAR_LOG`), whereas `registrar_pkg.reset_session` must be called explicitly to reset in-memory counters to `0`.

### 3. Constant Inlining & Recompilation
* Because PL/SQL inlines scalar constants from `reg_constants_pkg` into dependent packages at compile time, modifying a constant requires recompiling dependent packages (`reg_util_pkg`, `registrar_pkg`, `report_pkg`), while recompiling a package body (`ALTER PACKAGE registrar_pkg COMPILE BODY`) leaves its specification and dependents `VALID`.

---

## Verification & Testing Summary

| Phase | Verification Performed | Outcome |
| :--- | :--- | :--- |
| **Phase 0** | Executed `01_setup_and_baseline.sql` twice on a fresh schema and saved baseline outputs. | First run created `REGISTRAR_LOG` and `REGISTRAR_LOG_SEQ`; second run printed `already exists - kept.` cleanly. |
| **Phase 1** | Compiled `02_reg_constants_pkg.sql` and queried `reg_constants_pkg.c_tuition_per_credit` from `DUAL`. | Returned `150000`, confirming SQL accessibility. |
| **Phase 2** | Executed a multi-function `SELECT` against live `STUDENTS` and `COURSES` rows, testing `student_name(1010)` and `student_name('elie', 'kayitare')`. | All functions executed inside SQL without error and resolved overloads accurately. |
| **Phase 3** | Tested package initialization across separate SQL\*Plus sessions and repeated calls within the same session. | Initialization banner ran once per session; counters persisted across calls and reset to `0` on a new session or `reset_session`. |
| **Phase 4** | Compared `tuition_for_student` (`1001`–`1010`) and `course_report('Computer Science')` against Phase 0 baselines. | 100% match across all 10 student tuition totals and all Computer Science course grade distributions. |
| **Phase 5** | Executed `06_integration_test.sql` (`P1`–`P15`) and `07_package_management.sql`. | `P1`–`P13` passed, `P14` confirmed `PLS-00302` when uncommented, `P15` confirmed 75 baseline enrollments with 0 test log rows left behind, and all 4 packages compiled `VALID`. |

---

## Troubleshooting Log

1. **`ORA-00955` on Re-running Phase 0 Setup:** Wrapped `CREATE TABLE` and `CREATE SEQUENCE` in `USER_TABLES` / `USER_SEQUENCES` existence checks using `EXECUTE IMMEDIATE` so the setup script is safely idempotent.
2. **Missing Rejection Count on Invalid Course Code (`P6` — `XX999`):** The course-code overload of `enroll_student` caught `NO_DATA_FOUND` before delegating to the course-ID overload. Added `log_action` and `g_rejected` increment inside the `NO_DATA_FOUND` handler so the `P12` summary matched expected counts.
3. **Eliminating Hardcoded Business Literals:** Replaced an initial literal `150000` in `report_pkg.tuition_for_credits` with `reg_constants_pkg.c_tuition_per_credit`, then audited all four package bodies to confirm zero hardcoded constants (`150000`, `3.0`, `25`, `90`, `80`, `70`, `60`, `0.5`, `'Active'`) remained outside `reg_constants_pkg`.
