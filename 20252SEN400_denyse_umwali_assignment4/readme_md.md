# AUCA Registrar Module - PL/SQL Stored Procedures & Functions

**Author:** Umwali Denyse  
**Student ID:** 20252SEN400  
**Course:** INSY 8311 - Database Development with PL/SQL  
**Assignment:** Assignment 4 (Project)  

---

## 1. Module Overview & Architecture

The AUCA Registrar Module replaces raw, unvalidated `INSERT` and `UPDATE` SQL commands with business-rule-driven PL/SQL functions and stored procedures. All transactional activity—enrollments, rejections, score entries, and GPA updates—is logged to `REGISTRAR_LOG` with timestamp and user tracking.

### File Inventory
* `01_setup_and_baseline.sql`: Log table, sequence creation, and baseline data snapshots.
* `02_functions.sql`: Read-only helper functions enforce grade scales, capacity checks, and eligibility rules.
* `03_procedures.sql`: Core operational procedures (`pr_enroll_student`, `pr_record_score`, `pr_recalculate_gpa`, etc.).
* `04_batch_and_reports.sql`: Cursor-based batch GPA updates and department reports.
* `05_registration_day_test.sql`: End-to-end integration test block concluding with explicit `ROLLBACK`.

---

## 2. Key Design Decisions

### Why `fn_can_enroll` Returns `VARCHAR2` Instead of `BOOLEAN`
PL/SQL supports the native `BOOLEAN` type, but standard SQL query engines do not. 
1. **SQL Interoperability:** By returning a `VARCHAR2` status code (`OK`, `STUDENT NOT ACTIVE`, etc.), `fn_can_enroll` can be called directly within standard `SELECT` statements (e.g., `SELECT fn_can_enroll(1001, 101) FROM dual;`). If it returned `BOOLEAN`, running it inside an SQL query would cause an `ORA-00902: invalid datatype` error.
2. **Detailed Error Diagnostics:** Returning a string conveys *why* an enrollment failed immediately without requiring additional `OUT` parameters or complex exception structures.

### Adherence to Transaction Rule R9
None of the functions or procedures include `COMMIT` or `ROLLBACK` statements. The calling client application controls transaction boundaries.

---

## 3. Comparative Analysis & Testing Observations

### Phase 3 vs. Phase 0 GPA Comparison
When running `pr_recalculate_all_gpas`:
* Calling with `p_min_graded => 1` updates all students with at least 1 graded course whose stored GPA deviated from their actual calculated average.
* Calling with `p_min_graded => 3` filters out students who have taken fewer than 3 graded courses, isolating students with established academic histories.

---

## 4. Challenges & Lessons Learned
* **Parameter Modes (`IN OUT`):** Designing `pr_round_score` to receive and mutate a variable in place reinforced proper parameter mode handling.
* **Cursor Nesting & Parameterized Cursors:** Passing the parent row's `course_id` into the inner `c_enrollments` cursor inside `pr_course_report` provided efficient data scoping without duplicate joins.