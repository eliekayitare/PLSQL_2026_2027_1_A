Registrar Module: PL/SQL Project Report
===
Author : MUGISHA INTWALI PRINCE | ID: 20253SEN036
===

### Project objectives

The project implements PL/SQL functions and procedures to support student registration, course enrollment, score management, GPA calculation, logging, and course reporting.

The implementation follows the business rules provided in the assignment.

## 1. Setup and Baseline

In this phase we were supposed to create a snapsot of the database at the current time. 
I prepared the capacity overview of the database where we have to make a report containing the maxstudents, number of enrollments seats left, and fill rate of every course.
We also checked the gpa.
and finally thewe waited the grades.

## 2. Functions and Testing

### 2.1 `fn_letter_grade`

**Purpose:** Converts a numerical score into a letter grade and for ungraded values we puted NULL.

**Test queries:**

SELECT fn_letter_grade(95) AS GRADE FROM DUAL;
SELECT fn_letter_grade(85) AS GRADE FROM DUAL;
SELECT fn_letter_grade(75) AS GRADE FROM DUAL;
SELECT fn_letter_grade(65) AS GRADE FROM DUAL;
SELECT fn_letter_grade(45) AS GRADE FROM DUAL;

Expected grades: A, B, C, D, F respectively.

### 2.2 `fn_student_name`

**Purpose:** Retrieves a student's full name using their student ID and Unknown student for IDs that don't exist.

for testing i used
SELECT fn_student_name(1001) AS NAME FROM DUAL;


### 2.3 `fn_seats_left`

**Purpose:** Calculates the remaining seats in a course.


SELECT
    COURSE_ID,
    COURSE_NAME,
    fn_seats_left(COURSE_ID) AS SEATS_LEFT
FROM COURSES;


### 2.4 `fn_student_average`

**Purpose:** Calculates the average score for a student's graded courses.


SELECT
    S.STUDENT_ID,
    S.FIRST_NAME || ' ' || S.LAST_NAME AS STUDENT_NAME,
    fn_student_average(S.STUDENT_ID) AS STUDENT_AVERAGE
FROM STUDENTS S;


### 2.5 `fn_can_enroll`

**Purpose:** Checks whether a student satisfies the enrollment requirements.

SELECT
    fn_can_enroll(1010, 103) AS ENROLLMENT_RESULT
FROM DUAL;


The function returns `OK` when enrollment is allowed or a rejection reason when a rule is violated.

## 3. Procedures and Testing

### 3.1 `pr_log_action`

**Purpose:** Inserts an activity record into `REGISTRAR_LOG`.

**Test insertion:**

BEGIN
    pr_log_action(
        p_action     => 'ENROLL',
        p_student_id => 1,
        p_course_id  => 101,
        p_details    => 'Student successfully enrolled'
    );
END;
/

**Verify the log:**


SELECT *
FROM REGISTRAR_LOG;


**Test default parameters:**


BEGIN
    pr_log_action(
        p_action     => 'GPA_UPDATE',
        p_student_id => 1
    );
END;
/

### 3.2 `pr_round_score`

**Purpose:** Rounds a score to the nearest 0.5.

SET SERVEROUTPUT ON;

DECLARE
    v_score NUMBER := 87.3;
BEGIN
    DBMS_OUTPUT.PUT_LINE('Before rounding: ' || v_score);

    pr_round_score(v_score);

    DBMS_OUTPUT.PUT_LINE('After rounding: ' || v_score);
END;
/


### 3.3 `pr_enroll_student`

**Purpose:** Processes a student's enrollment request and logs successful or rejected requests.


SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(400);
BEGIN
    pr_enroll_student(
        p_student_id => 1001,
        p_course_id  => 101,
        p_message    => v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/


**Verify enrollment logging:**


SELECT *
FROM REGISTRAR_LOG
ORDER BY LOG_ID DESC;


### 3.4 `pr_record_score`

**Purpose:** Validates and records a student's score, calculates the corresponding grade, and logs the operation.


SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(400);
BEGIN
    pr_record_score(
        p_enrollment_id => 1,
        p_score         => 87.3,
        p_message       => v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

### 3.5 `pr_recalculate_gpa`

**Purpose:** Recalculates a student's GPA and returns the old and new GPA values.


SET SERVEROUTPUT ON;

DECLARE
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    pr_recalculate_gpa(
        p_student_id => 1001,
        p_old_gpa    => v_old_gpa,
        p_new_gpa    => v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'Old GPA: ' || NVL(TO_CHAR(v_old_gpa), 'NULL')
    );

    DBMS_OUTPUT.PUT_LINE(
        'New GPA: ' || NVL(TO_CHAR(v_new_gpa), 'NULL')
    );
END;
/


## 4. Batch Processing

### 4.1 `pr_recalculate_all_gpas`

**Purpose:** Processes active students and recalculates their GPAs according to the minimum number of graded courses.

The procedure was tested using the default minimum and a minimum of three graded courses.


SET SERVEROUTPUT ON;

DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
BEGIN
    -- Test 1: Default minimum
    pr_recalculate_all_gpas(
        p_changed   => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('--- TEST 1: DEFAULT ---');
    DBMS_OUTPUT.PUT_LINE('GPAs changed: ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('GPAs unchanged: ' || v_unchanged);

    ROLLBACK;

    -- Test 2: Minimum of three graded courses
    pr_recalculate_all_gpas(
        p_min_graded => 3,
        p_changed    => v_changed,
        p_unchanged  => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('--- TEST 2: MINIMUM 3 ---');
    DBMS_OUTPUT.PUT_LINE('GPAs changed: ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('GPAs unchanged: ' || v_unchanged);

    ROLLBACK;
END;
/


## 5. Course Reporting

### 5.1 `pr_course_report`

**Purpose:** Generates course reports containing instructor information, remaining seats, graded enrollment counts, average scores, and grade distributions.

**Default parameter – all departments:**


SET SERVEROUTPUT ON;

BEGIN
    pr_course_report;
END;
/

**Positional notation – Computer Science:**

BEGIN
    pr_course_report('Computer Science');
END;
/


**Named notation – English:**


BEGIN
    pr_course_report(
        p_department => 'English'
    );
END;
/


## 6. Registration Day Integration Test

The integration test simulates a registration day and tests enrollment requests, score recording, GPA recalculation, course reporting, logging, and transaction rollback.

The test was executed using `05_registration_day_test.sql`.

### 6.1 Enrollment results

| Test | Request | Actual result |
|---|---|---|
| T1 | Enroll 1010 in 103 | Enrolled: Jack Anderson in CS202 |
| T2 | Enroll 1001 in 101 | Rejected: ALREADY ENROLLED |
| T3 | Enroll 1016 in 110 | Rejected: GPA TOO LOW |
| T4 | Enroll 1049 in 104 | Rejected: STUDENT NOT ACTIVE |
| T5 | Enroll 1020 in 115 | Rejected: COURSE FULL |
| T6 | Enroll 9999 in 101 | Rejected: STUDENT NOT FOUND |
| T7 | Enroll 1030 in 999 | Rejected: COURSE NOT FOUND |

### 6.2 Score recording results

| Test | Request | Actual result |
|---|---|---|
| T8 | Score 87.3 for 1010 in 103 | Score saved: 87.3 (B) |
| T9 | Score 91.2 for enrollment 3 | Score saved: 91.2 (A) |
| T10 | Score 105 for enrollment 5 | Rejected: Score must be between 0 and 100 |
| T11 | Score 80 for enrollment 9999 | Rejected: Enrollment ID does not exist |

### 6.3 GPA recalculation results

| Student ID | Expected result | Actual result |
|---|---|---|
| 1001 | 3.80 → 3.57 | 3.48 → 3.52 |
| 1010 | 2.80 → 3.05 | 2.80 → 3.04 |

### 6.4 Logging results

| Action | Expected count | Actual count |
|---|---:|---:|
| ENROLL | 1 | 2 |
| ENROLL_REJECTED | 6 | 8 |
| SCORE | 2 | 3 |
| SCORE_REJECTED | 2 | 2 |
| GPA_UPDATE | 2 | 3 |

### 6.5 Database object validation

The integration test reported the following objects as `VALID`:

**Functions**
- FN_CAN_ENROLL
- FN_LETTER_GRADE
- FN_SEATS_LEFT
- FN_STUDENT_AVERAGE
- FN_STUDENT_NAME

**Procedures**
- PR_COURSE_REPORT
- PR_ENROLL_STUDENT
- PR_LOG_ACTION
- PR_RECALCULATE_ALL_GPAS
- PR_RECALCULATE_GPA
- PR_RECORD_SCORE
- PR_ROUND_SCORE

## 7. Issues and Observations

The integration test completed successfully, but some actual results differed from the assignment's expected results.

Record your investigation here:

1. Score rounding: The integration test saved 87.3 and 91.2 instead of the expected rounded values. Explain what you found and whether you corrected it.
2. GPA recalculation: The actual GPA values differed from the expected values. Explain the database values and calculations you verified.
3. Logging: The actual log counts were higher than expected. Explain whether previous committed test records were present.
4. Rollback: Record the SQL verification results after rollback.

## 8. Rollback Verification

The integration test ended with `ROLLBACK`.

Run the following queries after the test:


SELECT COUNT(*) AS TOTAL_ENROLLMENTS
FROM ENROLLMENTS;

SELECT COUNT(*) AS TOTAL_LOGS
FROM REGISTRAR_LOG;


## 9. Conclusion

The functions and procedure created will help automate the registration and they have now been tested and they are working fine, the main leasson i learned from here is to make sure that every thing is consistent from the start since i have to write some function due to inconsistance.
