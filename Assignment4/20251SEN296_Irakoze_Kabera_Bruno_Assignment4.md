# AUCA Registrar Module — Assignment 4

**Course:** INSY 8311 — Database Development with PL/SQL  
**Name:** Irakoze Kabera Bruno  
**ID:** 20251SEN296  


## 1. Project overview

I developed a PL/SQL Registrar Module to apply enrollment, score, grade, and GPA rules through stored functions and procedures. The module also records registrar actions in `REGISTRAR_LOG`.

## 2. Module organization

| Phase | Module | Main work |
|---|---|---|
| 1 | Setup and SQL baseline | Create the registrar log table and sequence; inspect baseline data. |
| 2 | Helper functions | Letter grade, student name, seats left, student average, and enrollment validation. |
| 3 | Core procedures | Logging, score rounding, enrollment, score recording, and individual GPA recalculation. |
| 4 | Batch processing and reports with cursors | Batch GPA recalculation and course/department reports. |
| 5 | Registration day integration test | Test enrollment, scores, GPA, reporting, object validity, and rollback. |


## 3. Design decisions

### Why `fn_can_enroll` returns `VARCHAR2`

I used `VARCHAR2` because the function must return either `ok` or the first reason that prevents enrollment. A Boolean value would only communicate true or false and would not explain the rejection. Oracle SQL also does not allow a PL/SQL Boolean function to be selected directly in an ordinary SQL query.

### Functions, procedures, and output parameters

I used functions for calculations and validation that return values. I used procedures for operations such as inserting enrollments, recording scores, writing log entries, recalculating GPA, and printing reports. I used `OUT` parameters to return messages, old and new GPA values, and batch changed/unchanged counts to the calling block.

### Audit logging and transaction control

I used `PR_LOG_ACTION` as the common logging procedure. Other procedures call it to record actions in `REGISTRAR_LOG`. I kept transaction control outside stored functions and procedures. The registration-day test ends with `ROLLBACK` so the test changes are not kept.

## 4. Business rules

| Rule | Description |
|---|---|
| R1 | Only students with status `Active` may enroll. |
| R2 | A student cannot enroll in the same course twice. |
| R3 | Active enrollments cannot exceed course capacity. |
| R4 | 500-level courses require GPA of at least 3.0. |
| R5 | Scores must be between 0 and 100 and are rounded to the nearest 0.5. |
| R6 | Letter grades are A, B, C, D, or F based on score ranges. |
| R7 | GPA is the average of graded scores divided by 25, rounded to two decimals and capped at 4.00. |
| R8 | Enrollment, rejection, score, and GPA changes are logged with database user and time. |
| R9 | Stored functions and procedures do not issue `COMMIT` or `ROLLBACK`. |

## 5. Testing results

### Phase 1 — Setup and SQL baseline

- I created `REGISTRAR_LOG` and `REGISTRAR_LOG_SEQ`.
- The baseline capacity report showed 15 courses, initially with zero active enrollments.
- Student 1050 had stored GPA 3.00 and calculated GPA 3.62.
- Students 1001, 1003, 1007, and 1009 each had one ungraded course.

### Phase 2 — Helper functions

The five functions compiled: `FN_LETTER_GRADE`, `FN_STUDENT_NAME`, `FN_SEATS_LEFT`, `FN_STUDENT_AVERAGE`, and `FN_CAN_ENROLL`.

Observed student averages:
- Student 1001, Alice Johnson: 88.50
- Student 1002, Bob Smith: 83.67
- Student 1003, Carol White: 86.50
- Student 1004, David Green: 77.17
- Student 1005, Emma Davis: 94.17

An enrollment validation test returned `student not active`.

### Phase 3 — Core procedures

The five procedures compiled: `PR_LOG_ACTION`, `PR_ROUND_SCORE`, `PR_ENROLL_STUDENT`, `PR_RECORD_SCORE`, and `PR_RECALCULATE_GPA`. The score-rounding test changed 87.3 to 87.5.

### Phase 4 — Batch processing and reports with cursors

The batch procedure results were:

| Test | Changed | Unchanged |
|---|---:|---:|
| Default minimum graded-course threshold | 50 | 0 |
| Minimum of 3 graded courses | 0 | 6 |

The course reports showed:

| Report | Courses | Graded records | Average |
|---|---:|---:|---:|
| Computer Science | 10 | 54 | 84.79 |
| English | 1 | 3 | 93.00 |
| All departments | 15 | 71 | 85.10 |

### Phase 5 — Registration day integration test

| Test | Request | Actual result |
|---|---|---|
| T1 | Enroll 1010 in 103 | Enrolled: Jack Anderson in CS202 |
| T2 | Enroll 1001 in 101 | Rejected: already enrolled |
| T3 | Enroll 1016 in 110 | Rejected: GPA too low |
| T4 | Enroll 1049 in 104 | Rejected: student not active |
| T5 | Enroll 1020 in 115 | Rejected: course full |
| T6 | Enroll 9999 in 101 | Rejected: student not found |
| T7 | Enroll 1030 in 999 | Rejected: course not found |
| T8 | Score 87.3 for 1010 in 103 | Saved as 87.5, grade B |
| T9 | Score 91.2 for enrollment 3 | Saved as 91, grade A |
| T10 | Score 105 for enrollment 5 | Rejected: score must be between 0 and 100 |
| T11 | Score 80 for enrollment 9999 | Rejected: enrollment not found |
| T12 | Recalculate GPA for 1001 | 3.54 → 3.57 |
| T13 | Recalculate GPA for 1010 | 2.82 → 3.05 |

The latest Computer Science report showed 10 courses, 56 graded records, average 84.95, and grade distribution A=24, B=23, C=9, D=0, F=0. The latest score messages showed uppercase grades B and A.

The validity query listed 12 functions and procedures, all reported as `VALID`. After rollback, the enrollment count was 75 and the total number of log rows was 50.

## 6. Verification notes and limitations

1. The action-count query grouped **all** rows in `REGISTRAR_LOG`. It returned `enroll=1`, `enroll_rejected=6`, `gpa_update=52`, `score=2`, and `score_rejected=2`. These are total table counts, not verified test-only counts. I must not describe `gpa_update=52` as 52 updates from this test.
2. The final output shows 50 total log rows after rollback. That count alone does not prove that no test-created log rows remain. I should isolate test rows or compare the count before and after the test.
3. My actual GPA results were 3.54 → 3.57 for student 1001 and 2.82 → 3.05 for student 1010. These differ from the assignment's illustrative expected values, so I report what I observed rather than replacing them with expected values.

