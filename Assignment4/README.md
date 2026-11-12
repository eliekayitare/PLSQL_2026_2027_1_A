# Assignment 4 – The AUCA Registrar Module (Procedures and Functions)

- **Student:** Rutaro Ngabonziza Didace
- **ID:** 26591
- **Course:** INSY 8311 – Database Development with PL/SQL
- **Branch:** `26591_rutaro_ngabonziza_didace_assignment4`
- **Database:** Oracle Database 21c XE, pluggable database XEPDB1
- **Schema:** STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, DEPARTMENTS + REGISTRAR_LOG

---

## 1. How the module is organised

The project folder holds five SQL scripts. They must be run in the order of their numbers:

| Script | Phase | Contents |
|---|---|---|
| `01_setup_and_baseline.sql` | 0 | Creates `REGISTRAR_LOG` (with a CHECK constraint on `action`) and `REGISTRAR_LOG_SEQ`, then runs three baseline queries: capacity overview, GPA check, waiting for grades |
| `02_functions.sql` | 1 | The five helper functions, plus SELECT statements that call them on real rows |
| `03_procedures.sql` | 2 | The five core procedures, plus test blocks (they end with `ROLLBACK`) |
| `04_batch_and_reports.sql` | 3 | The batch GPA procedure and the course report, plus their test calls |
| `05_registration_day_test.sql` | 4 | The Registration Day integration test (T1–T15), run as one transaction that ends with `ROLLBACK` |
| `26591_rutaro_ngabonziza_didace_assignment4.pdf` | – | The report: code, screenshots and the completed test table |

### Objects and how they depend on each other

```
fn_letter_grade      fn_student_name      fn_seats_left      fn_student_average
       |                    |                  |                    |
       |                    |            fn_can_enroll              |
       |                    |                  |                    |
pr_round_score              +------ pr_enroll_student               |
       |                                       |                    |
       +----------- pr_record_score            |            pr_recalculate_gpa
                           |                   |                    |
                           +---- pr_log_action +--------------------+
                                                                    |
                                     pr_recalculate_all_gpas -------+

pr_course_report  -> fn_seats_left, fn_letter_grade
```

### Functions (Phase 1; none of them change data, so all of them can be called from SQL)

| Function | Parameters (IN) | Returns | Rules |
|---|---|---|---|
| `fn_letter_grade` | `p_score` | 'A'–'F', or NULL for a NULL score | R6 |
| `fn_student_name` | `p_student_id` | 'First Last', or 'Unknown student' | – |
| `fn_seats_left` | `p_course_id` | max_students minus Active enrollments, or NULL if the course does not exist | R3 |
| `fn_student_average` | `p_student_id` | Average of graded scores (2 decimals), or NULL | R7 |
| `fn_can_enroll` | `p_student_id`, `p_course_id` | 'OK' or the first failing check | R1–R4 |

### Procedures (Phases 2 and 3; none of them COMMIT or ROLLBACK, per R9)

| Procedure | Parameters | Purpose | Rules |
|---|---|---|---|
| `pr_log_action` | `p_action` IN, `p_student_id` IN, `p_course_id` IN DEFAULT NULL, `p_details` IN DEFAULT NULL | The only code that inserts into REGISTRAR_LOG | R8 |
| `pr_round_score` | `p_score` IN OUT | Rounds to the nearest 0.5 | R5 |
| `pr_enroll_student` | `p_student_id` IN, `p_course_id` IN, `p_message` OUT | Enrolls or rejects a student, and logs the result | R1–R4, R8 |
| `pr_record_score` | `p_enrollment_id` IN, `p_score` IN, `p_message` OUT | Validates, rounds and saves a score and its grade | R5, R6, R8 |
| `pr_recalculate_gpa` | `p_student_id` IN, `p_old_gpa` OUT, `p_new_gpa` OUT | Recalculates and stores one student's GPA | R7, R8 |
| `pr_recalculate_all_gpas` | `p_min_graded` IN DEFAULT 1, `p_changed` OUT, `p_unchanged` OUT | Batch GPA recalculation (cursor FOR loop) | R7, R8 |
| `pr_course_report` | `p_department` IN DEFAULT NULL | Per-course report: explicit outer cursor, parameterised inner cursor | R3, R6 |

## 2. How to run

```bash
git checkout 26591_rutaro_ngabonziza_didace_assignment4
cd Assignment4
```

Connect as the schema owner in SQL Developer (F5, Run Script) or in SQL*Plus. Keep autocommit OFF, then run:

```sql
@01_setup_and_baseline.sql
@02_functions.sql
@03_procedures.sql
@04_batch_and_reports.sql
@05_registration_day_test.sql
```

- Script 01 drops and recreates `REGISTRAR_LOG`, so it can be run again.
- Scripts 03, 04 and 05 roll back their test changes, so the data stays at 75 enrollments. That way the Phase 4 expected results hold every time.

---

## 3. Design decisions

**Why `fn_can_enroll` returns VARCHAR2 instead of BOOLEAN**

Oracle SQL has no BOOLEAN data type. BOOLEAN exists only in PL/SQL, so a function returning it can be called from PL/SQL blocks but not from a SELECT statement. Returning a VARCHAR2 such as 'Y'/'N' (or a status message like 'COURSE FULL') works in both places. It can also tell the user why enrollment failed, which a simple TRUE/FALSE could not.

## 4. My testing process

No course was anywhere near full. CS202 was the fullest at 40% (10 of 25 seats) and PSY101 was the emptiest at 6.7%. This meant I couldn't test the "COURSE FULL" case on the real data, so in Phase 4 I had to shrink ENG101's capacity to 3 to trigger it. The baseline checks also found one student with a wrong GPA: 1050 Xander Morris, stored as 3.00 when rule R7 gives 3.62. Several students also had one ungraded course (1001, 1003, 1007 and 1009).

**Batch GPA compared with the Phase 0 GPA check:** The two checks use different thresholds. Phase 0 only listed students whose stored GPA differed from R7 by more than 0.5, and only one student (Xander Morris) did. The batch procedure counts any difference at all, even 0.01. So nearly every stored GPA is slightly off from R7, but only one is badly off. With p_min_graded => 3, only 6 changed, because only 6 students have three or more graded courses.

Test 8 showed the rounding working (87.3 stored as 87.5), and Test 11 (enrollment 9999) was logged with a blank student and course because that enrollment doesn't exist.

All 15 Registration Day tests matched the expected results, and after the rollback the test changes were undone (student 1049 is Active again and course 115 is back to 35 seats).

## 5. Lessons learned

I now understand that functions and procedures serve different purposes. A function returns a value and can be used inside a SELECT, as with fn_letter_grade, which handled NULL scores (an empty grade) and gave F for 59.5, so its boundary was correct. A procedure performs an action, such as the batch GPA update, and can report results back through OUT parameters (like how many rows changed or stayed the same) and take optional IN parameters like p_min_graded to change its behavior. I also learned that ROLLBACK undoes data changes but not sequence numbers. My log numbers started at 63 rather than 1 because rolled-back rows still used up sequence values.

## 6. Challenges faced

- Hidden line breaks in the data: Some instructor names contained a line break (for example "Dr." then "Brown" on the next line), which made the course report print across two lines. I fixed the report by replacing the line break with a space. This was a real data-quality problem.
- Not being able to test "COURSE FULL": I had to lower ENG101's capacity to 3 to create the scenario.
- Sequence numbers after rollback: I was surprised that log numbers started at 63 because rolled-back rows still consumed sequence values.
