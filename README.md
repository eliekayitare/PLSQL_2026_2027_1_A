# AUCA Registrar Module — PL/SQL Implementation (Assignment 4)

| Field | Details |
| :--- | :--- |
| **Student Name** | Eric Kayihura |
| **Student ID** | 29719 |
| **Institution** | Adventist University of Central Africa (AUCA) |
| **Lecturer** | René Ruganji |
| **Database** | Oracle Database (PL/SQL) |

---

## 1. Project Overview

This repository contains the complete Oracle PL/SQL backend implementation for the **AUCA Registrar Module**. The system automates student course enrollments, score validation and half-point rounding, GPA recalculations, department course reporting, and audit trail logging while enforcing business rules **R1–R9**.

---

## 2. Script Execution Order

Run each script sequentially in Oracle SQL Developer using **Run Script (`F5`)**:

| Step | Script File | Phase | Stored Objects & Components |
| :---: | :--- | :--- | :--- |
| **1** | `01_baseline_queries.sql` | Phase 0 | Baseline queries, `REGISTRAR_LOG` table, `REGISTRAR_LOG_SEQ` sequence |
| **2** | `02_functions.sql` | Phase 1 | `fn_letter_grade`, `fn_student_name`, `fn_seats_left`, `fn_student_average`, `fn_can_enroll` |
| **3** | `03_procedures.sql` | Phase 2 | `pr_log_action`, `pr_round_score`, `pr_enroll_student`, `pr_record_score`, `pr_recalculate_gpa` |
| **4** | `04_batch_and_reports.sql` | Phase 3 | `pr_recalculate_all_gpas`, `pr_course_report` |
| **5** | `05_registration_day_test.sql` | Phase 4 | Anonymous integration test block (`T1`–`T15`) with `ROLLBACK` |

---

## 3. Phase-by-Phase Technical Summary

### Phase 0: Baseline Setup & Audit Schema (`01_baseline_queries.sql`)
* **What I Learned:** How to inspect baseline dataset metrics (`STUDENTS`, `COURSES`, `ENROLLMENTS`) before building automation, and how to design an audit logging table (`REGISTRAR_LOG`) driven by `REGISTRAR_LOG_SEQ`, `USER`, and `SYSDATE`.
* **Challenges Faced:** Aligning column data types and nullability in `REGISTRAR_LOG` so all five audit actions (`ENROLL`, `ENROLL_REJECTED`, `SCORE`, `SCORE_REJECTED`, `GPA_UPDATE`) insert cleanly even when `course_id` is `NULL`.
* **Conclusion:** Establishing a verified baseline and dedicated audit table created a reliable foundation for tracking every transaction and rejection in subsequent phases.

---

### Phase 1: Helper Functions (`02_functions.sql`)
* **What I Learned:** How to encapsulate reusable business logic inside deterministic, read-only PL/SQL functions using `CASE` expressions, `%TYPE` anchored variables, and `NO_DATA_FOUND` exception handlers that return safe fallback values (`NULL` or `0`) instead of raising unhandled errors in SQL queries.
* **Challenges Faced:** Ordering validation checks inside `fn_can_enroll` so missing records (`STUDENT NOT FOUND`, `COURSE NOT FOUND`) and business constraints (`STUDENT NOT ACTIVE`, `ALREADY ENROLLED`, `COURSE FULL`, `GPA TOO LOW`) evaluate in the exact priority required by rules **R1–R5**.
* **Conclusion:** Isolating validation and grading rules into 5 modular functions eliminated duplicate SQL logic and simplified both standalone queries and Phase 2 procedures.

---

### Phase 2: Core Transactional Procedures (`03_procedures.sql`)
* **What I Learned:** How to structure transactional PL/SQL procedures with `IN`, `OUT`, and `IN OUT` parameters, reuse Phase 1 functions inside DML workflows, apply half-point score rounding (`pr_round_score`), and enforce **Rule R9** (omitting `COMMIT` and `ROLLBACK` inside stored routines so callers control transaction boundaries).
* **Challenges Faced:** Resolving `ORA-06519: active autonomous transaction detected and rolled back` caused by an earlier draft of `pr_log_action` containing `PRAGMA AUTONOMOUS_TRANSACTION` without an internal `COMMIT`. Dropping and recompiling `pr_log_action` without the pragma resolved the error and restored full **Rule R9** compliance.
* **Conclusion:** All 5 core procedures work cohesively—validating inputs, updating records, recalculating GPAs, and logging audit actions within a single caller-managed transaction.

---

### Phase 3: Batch Processing & Reports with Cursors (`04_batch_and_reports.sql`)
* **What I Learned:** When to use an implicit cursor `FOR` loop (`pr_recalculate_all_gpas`) versus an explicit cursor (`OPEN`, `FETCH`, `CLOSE`) paired with a parameterized inner cursor (`pr_course_report`), as well as invoking procedures via both positional and named (`=>`) notation.
* **Challenges Faced:** Fixing an `ORA-00904: "DEPARTMENT_NAME": invalid identifier` compilation error in `pr_course_report` by joining `COURSES` to `DEPARTMENTS` on `department_id` and referencing `d.name`.
* **Conclusion:** Cursor-driven processing enabled efficient batch GPA recalculations across active students and generated structured per-course grade distributions (`A`–`F`) filtered dynamically by department.

---

### Phase 4: Registration Day Integration Test (`05_registration_day_test.sql`)
* **What I Learned:** How to construct an end-to-end integration test block covering normal enrollments, edge-case rejections (`T1`–`T13`), audit log verification (`T14`), `USER_OBJECTS` validity checks, and full database restoration using `ROLLBACK` (`T15`).
* **Challenges Faced:** Accounting for prior session state changes (from running the Task 3.1 batch GPA update earlier in the same session) when interpreting starting GPA and log row counts in `T12`, `T14`, and `T15`, and verifying that `ROLLBACK` cleanly reverted all Phase 4 modifications.
* **Conclusion:** All 12 stored PL/SQL objects compiled with `STATUS = VALID`, and test cases `T1`–`T15` confirmed that the AUCA Registrar Module enforces all business rules accurately and safely.