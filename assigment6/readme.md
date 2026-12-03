# Assignment 6: Guarding Registrar Data with Database Triggers

**Author:** Shumbusho Benjamin B  
**Student ID:** 28841  
**Course:** INSY 8311 – Database Development with PL/SQL  
**Institution:** Adventist University of Central Africa (AUCA)  

---

## 1. Overview & Architecture

In our earlier work with `registrar_pkg`, we built a functional package to manage enrollments, grades, and course updates. However, it had a fundamental flaw: anyone logged into an SQL tool could run raw `INSERT` or `UPDATE` statements directly against the tables, completely bypassing our application rules.

This project solves that issue by shifting business rules straight into the database layer using PL/SQL triggers. Whether a transaction comes through a custom package or an ad-hoc SQL query, the database enforces compliance automatically.

### Project Scripts

| File Name | Purpose |
| :--- | :--- |
| `01_setup_and_baseline.sql` | Builds the `ENROLLMENT_AUDIT` log table and sequence, then checks existing baseline data. |
| `02_trg_support_pkg.sql` | Defines helper package `trg_support_pkg` with custom error constants, maintenance controls, and input validation routines. |
| `03_validation_triggers.sql` | Contains row-level `BEFORE` triggers for data sanitization, prerequisite/GPA checks, score formatting, and course safety. |
| `04_audit_cascade_triggers.sql` | Implements `AFTER` row triggers for audit trails and status cascades, plus statement-level triggers for capacity and system lockouts. |
| `05_report_pkg_audit.sql` | Extends `report_pkg` by adding the `audit_report` procedure using nested cursors. |
| `06_go_live_test.sql` | Executes a complete test suite (G1 through G18) in a single transaction, concluding with a full `ROLLBACK`. |
| `07_trigger_management.sql` | Provides administrative tools to verify trigger status, test toggling, and re-run baseline checks. |

---

## 2. Trigger Execution Flow on `ENROLLMENTS` `INSERT`

When a new row is added to the `ENROLLMENTS` table, the database triggers fire in the following sequence:

```
                  ┌────────────────────────────────────────┐
                  │          INSERT on ENROLLMENTS         │
                  └───────────────────┬────────────────────┘
                                      │
                                      ▼
             1. BEFORE STATEMENT: trg_enrollments_maintenance
             (Verifies system is active; blocks operation if maintenance mode is ON.)
                                      │
                                      ▼
             2. BEFORE ROW: trg_enrollments_before_insert
             (Supplies default dates/statuses; validates student status & GPA constraints.)
                                      │
                                      ▼
             3. BEFORE ROW: trg_enrollments_score (FOLLOWS step 2)
             (Validates score ranges, applies rounding, and derives letter grades.)
                                      │
                                      ▼
                           [ Row Inserted into Table ]
                                      │
                                      ▼
             4. AFTER ROW: trg_enrollments_audit
             (Writes an 'I' record with all row attributes into ENROLLMENT_AUDIT.)
                                      │
                                      ▼
             5. AFTER STATEMENT: trg_enrollments_capacity
             (Evaluates aggregate course totals to ensure maximum capacity is respected.)
```

---

## 3. Baseline Data Inspection (Phase 0)

Before enabling trigger constraints, three initial diagnostic queries were executed:

1. **Grade Mismatches:** Identified existing graded records where the recorded letter grade didn't line up with the numeric score.
2. **Over-Capacity Courses:** Checked whether active enrollments exceeded defined course limits (`max_students`).
3. **Data Formatting Flaws:** Located student records missing standard capitalization (`INITCAP`) or proper email formatting (`LOWER`).

---

## 4. Key Engineering Decisions

### Question 1: Why enforce course capacity (Rule R4) using a statement-level trigger?

Placing capacity checks inside a row-level `BEFORE INSERT` trigger causes Oracle to raise an `ORA-04091: table is mutating` error, because a row trigger cannot query the very table being modified. Furthermore, row-level checks fail to account for multi-row operations (e.g., bulk `INSERT INTO ... SELECT`), as each row is evaluated independently without visibility into the full batch.

Moving this verification to an **`AFTER STATEMENT`** trigger (`trg_enrollments_capacity`) resolves both challenges:
* It executes after statement completion, so the table is no longer mutating.
* It evaluates overall counts with `GROUP BY course_id HAVING COUNT(*) > max_students`. If any course breaches capacity, an error is raised and Oracle rolls back the entire operation.

### Question 2: Why isolate trigger management from the Go-Live test suite?

`06_go_live_test.sql` runs tests G1 to G18 inside a **single transaction** and ends with a `ROLLBACK` to preserve database integrity. 

DDL commands such as `ALTER TRIGGER ... DISABLE` issue implicit commits in Oracle. Including DDL inside the main test script would force a commit, leaving test data behind. Placing management tasks in `07_trigger_management.sql` keeps administrative actions separate from reversible testing.

### Question 3: Is keeping validation checks inside `registrar_pkg` still necessary?

Even though triggers handle student status (R3), capacity (R4), and GPA requirements (R11), keeping package-level checks provides a **defense-in-depth** architecture:
1. **User Experience:** Applications calling package procedures receive immediate, user-friendly error messages prior to hit-level execution.
2. **Database Integrity:** Database triggers act as the final backstop. If anyone connects directly via SQL tools, the data model remains protected against invalid states.

---

## 5. Practical Insights & Findings

* **Centralized Error Architecture:** Consolidating error handling in `trg_support_pkg` simplified trigger logic and kept messaging consistent across the board.
* **Mutating Table Mitigation:** In `trg_courses_protect`, querying `ENROLLMENTS` directly instead of referencing package utilities prevented `ORA-04091` issues when updating `COURSES`.
* **Explicit Trigger Ordering:** Utilizing `FOLLOWS` on `trg_enrollments_score` guaranteed deterministic execution after `trg_enrollments_before_insert`.