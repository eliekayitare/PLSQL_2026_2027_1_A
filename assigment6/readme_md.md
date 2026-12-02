# Assignment 6: Guarding the Registrar Data with Triggers

**Author:** Mugisha Freddy  
**Student ID:** 20251SEN002  
**Course:** INSY 8311 – Database Development with PL/SQL  
**Institution:** Adventist University of Central Africa (AUCA)  

---

## 1. Overview & Architecture

Back in Assignment 4 and Assignment 5, I built the `registrar_pkg` module to handle student enrollments, course updates, and grading. While that package worked well when used properly, it had a major flaw: anyone opening SQL Developer could write a direct `UPDATE` or `INSERT` statement and bypass every rule I had put in place. 

This project solves that problem by pushing our core business rules directly into the database using PL/SQL triggers. Now, whether someone uses the package or writes raw SQL commands, the database automatically enforces every rule.

### Project Files Overview

| Script Name | Purpose & Contents |
| :--- | :--- |
| `01_setup_and_baseline.sql` | Sets up the `ENROLLMENT_AUDIT` table and sequence, then runs initial SQL queries to check existing data issues. |
| `02_trg_support_pkg.sql` | Creates a helper package (`trg_support_pkg`) to hold custom error numbers, standard error messages, maintenance mode toggles, and formatting helpers. |
| `03_validation_triggers.sql` | Contains row-level `BEFORE` triggers that clean up input data, check prerequisites, format scores/grades, and protect course limits. |
| `04_audit_cascade_triggers.sql` | Sets up `AFTER` row triggers for audit logging and cascading status changes, plus statement-level triggers for course capacity and system maintenance. |
| `05_report_pkg_audit.sql` | Updates `report_pkg` from Assignment 5 by adding an `audit_report` procedure built with nested cursors. |
| `06_go_live_test.sql` | Runs a full simulation test (tests G1 to G18) using raw SQL inside a single transaction, finishing with a full `ROLLBACK`. |
| `07_trigger_management.sql` | A script for database administrators to inspect trigger statuses, test disabling/enabling triggers safely, and rerun the initial baseline queries. |

---

## 2. How Triggers Fire on an `ENROLLMENTS` `INSERT`

When someone inserts a new row into the `ENROLLMENTS` table, Oracle fires the triggers in this order:

```
                  ┌────────────────────────────────────────┐
                  │          INSERT on ENROLLMENTS         │
                  └───────────────────┬────────────────────┘
                                      │
                                      ▼
             1. BEFORE STATEMENT: trg_enrollments_maintenance
             (Checks if maintenance mode is ON. If TRUE, blocks statement.)
                                      │
                                      ▼
             2. BEFORE ROW: trg_enrollments_before_insert
             (Fills missing dates/status; checks student status & GPA requirements.)
                                      │
                                      ▼
             3. BEFORE ROW: trg_enrollments_score (FOLLOWS step 2)
             (Validates 0-100 score range, rounds score, derives letter grade.)
                                      │
                                      ▼
                           [ Row Inserted into Table ]
                                      │
                                      ▼
             4. AFTER ROW: trg_enrollments_audit
             (Logs action 'I' along with new row details into ENROLLMENT_AUDIT.)
                                      │
                                      ▼
             5. AFTER STATEMENT: trg_enrollments_capacity
             (Runs a aggregate check across courses to ensure max capacity isn't exceeded.)
```

---

## 3. Initial Data Quality Check (Phase 0 Baseline)

Before enabling any triggers, I ran three baseline queries to see how clean the initial data was:

1. **Grade Mismatches:** I queried graded enrollments where the stored letter grade did not match the actual score based on rule R5.
2. **Over-Capacity Courses:** I checked if any course had more `Active` enrollments than its allowed `max_students`. (Result: **0 courses** were over capacity initially).
3. **Badly Formatted Students:** I searched for student names that weren't properly capitalized (`INITCAP`) or emails that were not lowercased (`LOWER`).

---

## 4. Design & Technical Questions

### Question 1: Why use a statement-level trigger for course capacity (Rule R4)?

When I first tried putting the capacity check inside a row-level `BEFORE INSERT` trigger on `ENROLLMENTS`, Oracle threw an `ORA-04091: table is mutating` error. This happens because a row-level trigger cannot read the same table that is currently being modified. 

Additionally, row-level triggers cannot reliably catch multi-row operations. If someone runs a bulk `INSERT INTO enrollments SELECT ...`, a row trigger checks rows one by one without seeing the full batch, making it easy to exceed course limits.

Moving the check to an **`AFTER STATEMENT`** trigger (`trg_enrollments_capacity`) solves both issues:
* It fires only after the SQL statement has finished updating the table, so the table is no longer "mutating."
* It checks the entire table using `GROUP BY course_id HAVING COUNT(*) > max_students`. If any course ends up over-capacity, it raises an error and Oracle rolls back the entire batch statement.

### Question 2: Why keep trigger management separate from the Go-Live test?

In `06_go_live_test.sql`, the goal is to run all test scenarios (G1 through G18) inside a **single transaction** and then issue a `ROLLBACK` to leave the database clean and untouched.

Commands like `ALTER TRIGGER ... DISABLE` or `ALTER TRIGGER ... ENABLE` are DDL (Data Definition Language) statements. In Oracle, DDL statements automatically issue an implicit `COMMIT` before and after running. If I included `ALTER TRIGGER` inside the Go-Live test script, it would accidentally commit all test modifications to the database permanently. 

To keep the test clean and reversible, all `ALTER TRIGGER` commands were placed in a dedicated DBA script (`07_trigger_management.sql`).

### Question 3: Should we keep validation checks inside `registrar_pkg`?

Now that database triggers enforce active student status (R3), course capacity (R4), and GPA limits for 500-level courses (R11), the manual checks inside `registrar_pkg` seem redundant.

**My Approach: Keep the package checks.**

Having checks in both places provides a solid **defense-in-depth** strategy:
1. **Better User Experience:** Checking rules early in PL/SQL packages lets us return friendly, custom error messages directly to front-end applications before hitting database execution layers.
2. **Bulletproof Database:** Triggers serve as the ultimate backstop. If a developer or admin connects directly via SQL Developer or an external tool, the triggers guarantee that no bad data enters the database.

---

## 5. Lessons Learned & Challenges

* **Centralized Error Handling:** Keeping all error codes (`-20101` to `-20109`) inside `trg_support_pkg` made my triggers much cleaner. Instead of hardcoding numbers, I used named constants and a single `raise_error` procedure.
* **Managing Mutating Tables:** When writing `trg_courses_protect`, I realized I couldn't use `reg_util_pkg.seats_left` because it queries `COURSES` while `COURSES` is actively being updated. Counting rows directly from `ENROLLMENTS` avoided the `ORA-04091` error.
* **Controlling Firing Order:** Using the `FOLLOWS` clause on `trg_enrollments_score` ensured it consistently ran after `trg_enrollments_before_insert`, avoiding any sequencing issues.