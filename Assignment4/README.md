# INSY 8311 Assignment 4: AUCA Registrar Module

**Student:** Cadeau Fabrice Kelly  
**Student ID:** 20252SEN042  
**Schema:** LECTURER on Oracle XEPDB1

## How I ran the scripts

I connected to the lab database as `LECTURER` and ran the files in this order:

1. `01_setup_and_baseline.sql`
2. `02_functions.sql`
3. `03_procedures.sql`
4. `04_batch_and_reports.sql`
5. `05_registration_day_test.sql`

The lab already had the course tables and `ENROLLMENT_SEQ`. I created `REGISTRAR_LOG` and its sequence in Phase 0. The procedures leave transaction control to the caller. The final Phase 4 block rolls back the test's table changes; Oracle sequence numbers still advance after rollback.

## What is in each file

- Phase 0 creates the audit table and prints the capacity, GPA-check, and ungraded-course results.
- Phase 1 defines five helper functions and calls them from SQL.
- Phase 2 defines the log, enrollment, score, and GPA procedures.
- Phase 3 processes GPAs with a cursor and prints course and department reports.
- Phase 4 runs the Registration Day scenario, checks the log and object statuses, and rolls back.

The screenshots `01.1.png`-`01.4.png`, `02.1.png`-`02.6.png`, `03.png`, `04.1.png`-`04.4.png`, and `05.1.png`-`05.4.png` are the SQL Developer outputs used in the report.

## Decisions I can explain

I made `fn_can_enroll` return `VARCHAR2` because the function is called from SQL and needs to return the first reason an enrollment is rejected. PL/SQL `BOOLEAN` cannot be used as a normal SQL `SELECT` result.

The function checks student status before the course, duplicate enrollment before capacity, and capacity before the 500-level GPA requirement. It calls `fn_seats_left` for the capacity check. `pr_log_action` is the one place that inserts audit rows. `pr_round_score` uses an `IN OUT` parameter so the rounded score comes back through the same variable.

For GPA, I average only non-NULL scores, divide by 25, round to two decimal places, and cap the result at 4.00. If a student has no graded courses, the procedure returns the current GPA without changing it.

## Results I observed

### Phase 0

The capacity report returned 15 courses. CS202 was 40% full with 10 active enrollments and 15 seats left. The GPA check found Xander Morris (1050): stored GPA 3.00 versus 3.62 under R7, a difference of -0.62. Students 1001, 1003, 1007, and 1009 each had one ungraded course.

### Phases 1-3

The five functions and five Phase 2 procedures compiled without errors. The rounding example changed 87.3 to 87.5. In Phase 3, the default GPA run reported 50 changed and 0 unchanged; with a three-course minimum it reported 0 changed and 6 unchanged. The course report ran for Computer Science, English, and all departments.

### Phase 4

| Test | Actual result |
|---|---|
| T1 | Enrolled: Jack Anderson in CS202 |
| T2 | Rejected: ALREADY ENROLLED |
| T3 | Rejected: GPA TOO LOW |
| T4 | Rejected: STUDENT NOT ACTIVE |
| T5 | Rejected: COURSE FULL |
| T6 | Rejected: STUDENT NOT FOUND |
| T7 | Rejected: COURSE NOT FOUND |
| T8 | Score saved: 87.5 (B) |
| T9 | Score saved: 91 (A) |
| T10 | Rejected: score must be between 0 and 100 |
| T11 | Rejected: enrollment not found |
| T12 | Student 1001 GPA: 3.54 -> 3.57 |
| T13 | Student 1010 GPA: 2.82 -> 3.05 |
| T14 | ENROLL 1; ENROLL_REJECTED 6; SCORE 2; SCORE_REJECTED 2; GPA_UPDATE 2 |
| T15 | After rollback: 75 enrollments; 0 test log rows |

The assignment lists starting GPAs of 3.80 and 2.80 for T12 and T13. My lab returned 3.54 and 2.82 instead, while the recalculated values matched the expected results. I used the values printed by Oracle in the Actual result column. The Phase 4 output showed all 12 functions and procedures as `VALID`.

## What I learned

I got practice making rules reusable: the enrollment procedure asks `fn_can_enroll`, the score procedure reuses `pr_round_score` and `fn_letter_grade`, and the reports reuse the same helpers. I also saw why the caller should control a transaction: the test can show its changes and then restore the lab data with one rollback.

The part I had to check most carefully was the GPA comparison. The expected starting values did not match my lab, so I compared the printed old and new values instead of copying the expected values into my report. The screenshots also helped me confirm that compiling each object was followed by a full integration run.
