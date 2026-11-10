# Registrar Module: README

## How the module is organised

## What I did

The registration module was implemented in five stages. Phase 0 involved creating the log table and adding a `CHECK` constraint on the action names. Three basic queries were created to take snapshots of the data in Phase 0. Five helper functions were written in Phase 1 along with their proof using one `SELECT` on real rows. The procedures that implement the logging, rounding, enrollment, scoring and GPA calculation were written in Phase 2. Cursors were used in Phase 3 for a batch GPA run and course report. Phase 4 had only one integration test that mimics a busy registration day ending with `ROLLBACK`.
| Filename | Phase | Content of the File | Dependent upon |
|---|---|---|---|
| `01_setup_and_baseline.sql` | 0 | `REGISTRAR_LOG` table, `REGISTRAR_LOG_SEQ`, 3 simple SQL statements to generate baselines | existing tables `STUDENTS`, `COURSES`, `ENROLLMENTS` |
| `02_functions.sql` | 1 | `fn_letter_grade`, `fn_student_name`, `fn_seats_left`, `fn_student_average`, `fn_can_enroll` | Phase 0 |
| `03_procedures.sql` | 2 | `pr_log_action`, `pr_round_score`, `pr_enroll_student`, `pr_record_score`, `pr_recalculate_gpa` | Phases 0 and 1 |
| `04_batch_reports.sql` | 3 | `pr_recalculate_all_gpas`, `pr_course_report` | Phases 1 and 2 |
| `05_registration_day_test.sql` | 4 | Integration test in single transaction which ends up with `ROLLBACK` | all files above |

The levels must be completely:

* Functions (Phase 1) will do nothing more than read data and return a result. They don’t change anything, so they can safely be called from SQL.
* Procedures (Phase 2) have the full control over changes (`INSERT` and `UPDATE`) and logging.
* Batch and reporting procedures (Phase 3) iterate over the data and invoke the Phase 2 procedures rather than duplicating their logic.
* The test procedure (Phase 4) invokes only public procedures, just like a real-world application.

### Business rules used

here  below rule values are stored at a single location each so that they can be easily modified.

| Rule | Description | Storage Location |
|---|---|---|
| R1 | Student's status should be `Active` | `fn_can_enroll` |
| R2 | No duplicate Active enrollment for the same course | `fn_can_enroll` |
| R3 | There is an available seat (`fn_seats_left > 0`) | `fn_can_enroll` |
| R4 | Minimum GPA of 2.75 | constant `c_min_gpa` in `fn_can_enroll` |
| R5 | Score between 0 and 100 and rounding to nearest 0.5 | `pr_record_score`, `pr_round_score` |
| R6 | A >= 88, B >= 80, C >= 70, D >= 60, else F | `fn_letter_grade` |
| R7 | GPA = average score / 25, 2 decimal places | `pr_recalculate_gpa`, baseline query 2 |
| R8 | Every procedure uses `pr_log_action` for logging | all procedures |



## Design decisions

* **The function `fn_can_enroll` returns `VARCHAR2`, not `BOOLEAN`.** Here are two reasons.
  1. `BOOLEAN` is a type of PL/SQL.BOOLEAN functions are not available in SELECT statement. Attempting to use a BOOLEAN function in a SELECT statement results in error like ORA-00902 (invalid datatype). On the contrary, VARCHAR2 functions are valid in SQL, PL/SQL and in test queries.
  2. Boolean value can only say `YES` or `NO`. The VARCHAR2 value may say either `OK` or the first rule that was not fulfilled. This text is reused as the log detail and as the rejection message in `pr_enroll_student`.
* **One logging procedure.** All logs go through `pr_log_action`. If the log format changes, only one procedure is to be fixed. Indeed, this is the case when the first version of this procedure used a non-existent column name.
* **A `CHECK` constraint on `action`.** The error ORA-02290 is raised on a typo in an action name rather than a bad data being silently inserted.

## My challenges

* **Column name error in the log.** My first `pr_log_action` was added to `log_date`, while there should have been `logged_by` and `logged_at`. I corrected it after comparing my code with the actual table in SQL Developer.
* **ORA-02290 in my first logger test.** The name `'TEST'` was not one of the approved actions. I tested with `'ENROLL'`, and then removed my test row.
* **All enrollments failed with "student not active".** The data showed all students to be Active, and the issue was with the status verification procedure inside `fn_can_enroll`, not the procedures. I revised the function, and made the status comparison explicit.
* **The letter was returned in lower case.** It was shown as `(b)` instead of `(B)`. I corrected it using `UPPER()` in `pr_record_score`.
* **Counting only this run's log entries.** As the log table contained old entries, I saved the last `log_id` before running the test and considered only entries after it.

---

## SQL Codes & Expected Test Results

Below is the expected output for each test case.

### PHASE 0: Setup and SQL Baseline (`01_setup_and_baseline.sql`)

#### 0.1: The log table and sequence, 0.2: Baseline queries

```sql

-- 0.1 The log table
 --------------------------------------------------------------
CREATE TABLE registrar_log (
    log_id     NUMBER         CONSTRAINT pk_registrar_log PRIMARY KEY,
    action     VARCHAR2(30)   NOT NULL,
    student_id NUMBER,
    course_id  NUMBER,
    details    VARCHAR2(400),
    logged_by  VARCHAR2(30)   DEFAULT USER,
    logged_at  DATE           DEFAULT SYSDATE,
    CONSTRAINT chk_log_action CHECK
        (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE',
                    'SCORE_REJECTED', 'GPA_UPDATE'))
);

CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1;


-- Query 1: Capacity overview (courses with no enrollments still appear)
SELECT c.course_code,
       c.course_name,
       c.max_students,
       COUNT(e.enrollment_id)                                   AS active_enrollments,
       c.max_students - COUNT(e.enrollment_id)                  AS seats_left,
       ROUND(COUNT(e.enrollment_id) / c.max_students * 100, 1)  AS fill_rate_pct
  FROM courses c
  LEFT JOIN enrollments e
         ON e.course_id = c.course_id
        AND e.status    = 'Active'
 GROUP BY c.course_id, c.course_code, c.course_name, c.max_students
 ORDER BY fill_rate_pct DESC, c.course_code;

-- Query 2: GPA check (stored GPA differs from R7 by more than 0.5)
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
       s.gpa                              AS stored_gpa,
       r.r7_gpa                           AS r7_gpa,
       ROUND(ABS(s.gpa - r.r7_gpa), 2)    AS difference
  FROM students s
  JOIN (SELECT student_id,
               ROUND(AVG(score) / 25, 2) AS r7_gpa
          FROM enrollments
         WHERE score IS NOT NULL
         GROUP BY student_id) r
    ON r.student_id = s.student_id
 WHERE ABS(s.gpa - r.r7_gpa) > 0.5
 ORDER BY s.student_id;

-- Query 3: Waiting for grades (EXISTS + scalar subquery, no join)
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
       (SELECT COUNT(*)
          FROM enrollments e2
         WHERE e2.student_id = s.student_id
           AND e2.score IS NULL)          AS ungraded_courses
  FROM students s
 WHERE EXISTS (SELECT 1
                 FROM enrollments e
                WHERE e.student_id = s.student_id
                  AND e.score IS NULL)
 ORDER BY ungraded_courses DESC, s.student_id;
```
Result:  COURSE_COD COURSE_NAME MAX_STUDENTS ACTIVE_ENROLLMENTS SEATS_LEFT FILL_RATE_PCT
CS202 PL/SQL Programming                                                                                             25                  3         22            12
CS201      Database Management Systems                                                                                    30                  3         27            10
CS101      Introduction to Programming                                                                                    35                  3         32           8.6
CS301      Data Structures                                                                                                30                  2         28           6.7
CS401      Algorithms                                                                                                     25                  1         24             4
CS302      Web Development                                                                                                35                  1         34           2.9
BUS101     Business Communication                                                                                         40                  0         40             0
CS402      Software Engineering                                                                                           30                  0         30             0
CS403      Computer Networks                                                                                              28                  0         28             0
CS404      Operating Systems                                                                                              30                  0         30             0
CS501      Machine Learning                                                                                               20                  0         20             0

COURSE_COD COURSE_NAME                                                                                          MAX_STUDENTS ACTIVE_ENROLLMENTS SEATS_LEFT FILL_RATE_PCT
---------- ---------------------------------------------------------------------------------------------------- ------------ ------------------ ---------- -------------
ENG101     English Composition                                                                                            35                  0         35             0
MATH101    Calculus I                                                                                                     40                  0         40             0
MATH201    Linear Algebra                                                                                                 35                  0         35             0
PSY101     Introduction to Psychology                                                                                     45                  0         45             0

15 rows selected. 

no rows selected

STUDENT_ID STUDENT_NAME                                                                                          UNGRADED_COURSES
---------- ----------------------------------------------------------------------------------------------------- ----------------
      1001 Alice Johnson                                                                                                        1
      1003 Carol White                                                                                                          1


             
### PHASE 1: Helper Functions (`02_functions.sql`)

#### 1.1 to 1.5: The five functions and the proof `SELECT`

```sql
-- =====================================================================
-- 02_functions.sql   (PHASE 1: helper functions, none change data)

-- 1. fn_letter_grade (R6)
CREATE OR REPLACE FUNCTION fn_letter_grade (p_score IN NUMBER)
RETURN VARCHAR2 DETERMINISTIC IS
BEGIN
    RETURN CASE
               WHEN p_score IS NULL THEN NULL
               WHEN p_score >= 88   THEN 'A'      -- R6
               WHEN p_score >= 80   THEN 'B'
               WHEN p_score >= 70   THEN 'C'
               WHEN p_score >= 60   THEN 'D'
               ELSE 'F'
           END;
END fn_letter_grade;
/

-- 2. fn_student_name
CREATE OR REPLACE FUNCTION fn_student_name (p_student_id IN NUMBER)
RETURN VARCHAR2 IS
    v_name VARCHAR2(120);
BEGIN
    SELECT first_name || ' ' || last_name
      INTO v_name
      FROM students
     WHERE student_id = p_student_id;
    RETURN v_name;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown student';
END fn_student_name;
/

-- 3. fn_seats_left
CREATE OR REPLACE FUNCTION fn_seats_left (p_course_id IN NUMBER)
RETURN NUMBER IS
    v_max    NUMBER;
    v_active NUMBER;
BEGIN
    SELECT max_students
      INTO v_max
      FROM courses
     WHERE course_id = p_course_id;

    SELECT COUNT(*)
      INTO v_active
      FROM enrollments
     WHERE course_id = p_course_id
       AND status    = 'Active';

    RETURN v_max - v_active;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END fn_seats_left;
/

-- 4. fn_student_average (NULL if nothing graded)
CREATE OR REPLACE FUNCTION fn_student_average (p_student_id IN NUMBER)
RETURN NUMBER IS
    v_avg NUMBER;
BEGIN
    SELECT ROUND(AVG(score), 2)
      INTO v_avg
      FROM enrollments
     WHERE student_id = p_student_id
       AND score IS NOT NULL;
    RETURN v_avg;
END fn_student_average;
/

-- 5. fn_can_enroll: first failing rule, in the required order
CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN NUMBER,
    p_course_id  IN NUMBER
) RETURN VARCHAR2 IS
    c_min_gpa CONSTANT NUMBER := 2.75;            -- R4
    v_status  students.status%TYPE;
    v_gpa     students.gpa%TYPE;
    v_course  NUMBER;
    v_dup     NUMBER;
    v_seats   NUMBER;
BEGIN
    -- Student exists?
    BEGIN
        SELECT status, gpa
          INTO v_status, v_gpa
          FROM students
         WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;

    -- R1: student must be Active
    IF v_status IS NULL OR v_status <> 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- Course exists?
    SELECT COUNT(*) INTO v_course
      FROM courses
     WHERE course_id = p_course_id;
    IF v_course = 0 THEN
        RETURN 'COURSE NOT FOUND';
    END IF;

    -- R2: not already enrolled
    SELECT COUNT(*) INTO v_dup
      FROM enrollments
     WHERE student_id = p_student_id
       AND course_id  = p_course_id
       AND status     = 'Active';
    IF v_dup > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    -- R3: seats left
    v_seats := fn_seats_left(p_course_id);
    IF v_seats <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- R4: minimum GPA
    IF v_gpa IS NULL OR v_gpa < c_min_gpa THEN
        RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
END fn_can_enroll;
/

-- ---------------------------------------------------------------------
-- One SELECT that calls all five functions on real rows
-- ---------------------------------------------------------------------
SELECT s.student_id,
       fn_student_name(s.student_id)                          AS student_name,
       fn_student_average(s.student_id)                       AS avg_score,
       fn_letter_grade(fn_student_average(s.student_id))      AS letter,
       fn_seats_left(101)                                     AS seats_left_cs101,
       fn_can_enroll(s.student_id, 101)                       AS can_enroll_cs101
  FROM students s
 WHERE s.student_id BETWEEN 1001 AND 1010
 ORDER BY s.student_id;

-- Course-based variant
SELECT course_code, fn_seats_left(course_id) AS seats_left
  FROM courses
 ORDER BY course_code;
```

Result: the final `SELECT` shows names, averages, letter grades, seats left and the `fn_can_enroll` answer for students 1001 to 1010, which proves that every function works inside SQL.
Actual: 15 rows selected.

### PHASE 2: Core Procedures (`03_procedures.sql`)

#### 2.1 `pr_log_action`, 2.2 `pr_round_score`, 2.3 `pr_enroll_student`, 2.4 `pr_record_score`, 2.5 `pr_recalculate_gpa`

```sql
SET SERVEROUTPUT ON

-- ---------------------------------------------------------------------
-- 2.1 pr_log_action (R8)
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN VARCHAR2,
    p_student_id IN NUMBER,
    p_course_id  IN NUMBER   DEFAULT NULL,
    p_details    IN VARCHAR2 DEFAULT NULL
) IS
BEGIN
    INSERT INTO registrar_log (log_id, action, student_id, course_id,
                               details, logged_by, logged_at)
    VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
            p_details, USER, SYSDATE);
END pr_log_action;
/

-- ---------------------------------------------------------------------
-- 2.2 pr_round_score (R5)
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
) IS
BEGIN
    IF p_score IS NOT NULL THEN
        p_score := ROUND(p_score * 2) / 2;
    END IF;
END pr_round_score;
/

-- Test: 87.3 must become 87.5
DECLARE
    v_score NUMBER := 87.3;
BEGIN
    DBMS_OUTPUT.PUT_LINE('Before: ' || v_score);
    pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('After : ' || v_score);
END;
/

-- ---------------------------------------------------------------------
-- 2.3 pr_enroll_student
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN  NUMBER,
    p_course_id  IN  NUMBER,
    p_message    OUT VARCHAR2
) IS
    v_check        VARCHAR2(500);
    v_student_name VARCHAR2(200);
    v_course_code  courses.course_code%TYPE;
BEGIN
    v_check := fn_can_enroll(p_student_id, p_course_id);

    IF v_check = 'OK' THEN
        INSERT INTO enrollments (enrollment_id, student_id, course_id,
                                 enrollment_date, status, grade, score)
        VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id,
                TRUNC(SYSDATE), 'Active', NULL, NULL);

        SELECT first_name || ' ' || last_name
          INTO v_student_name
          FROM students
         WHERE student_id = p_student_id;

        SELECT course_code
          INTO v_course_code
          FROM courses
         WHERE course_id = p_course_id;

        pr_log_action('ENROLL', p_student_id, p_course_id,
                      'Enrolled in ' || v_course_code);
        p_message := 'Enrolled: ' || v_student_name || ' in ' || v_course_code;
    ELSE
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_check);
        p_message := 'Rejected: ' || v_check;
    END IF;
END pr_enroll_student;
/

-- ---------------------------------------------------------------------
-- 2.4 pr_record_score (R5)
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN  NUMBER,
    p_score         IN  NUMBER,
    p_message       OUT VARCHAR2
) IS
    v_score      NUMBER := p_score;
    v_grade      VARCHAR2(2);
    v_old_score  NUMBER;
    v_student_id NUMBER;
    v_course_id  NUMBER;
BEGIN
    -- MAX() returns NULLs (not NO_DATA_FOUND) when the ID does not exist
    SELECT MAX(student_id), MAX(course_id), MAX(score)
      INTO v_student_id, v_course_id, v_old_score
      FROM enrollments
     WHERE enrollment_id = p_enrollment_id;

    -- R5: valid range is 0 to 100
    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
        pr_log_action('SCORE_REJECTED', v_student_id, v_course_id,
                      'Enrollment ' || p_enrollment_id ||
                      ': invalid score ' || NVL(TO_CHAR(p_score), 'NULL'));
        p_message := 'Rejected: score must be between 0 and 100';
        RETURN;
    END IF;

    pr_round_score(v_score);
    v_grade := UPPER(fn_letter_grade(v_score));

    UPDATE enrollments
       SET score = v_score,
           grade = v_grade
     WHERE enrollment_id = p_enrollment_id;

    IF SQL%ROWCOUNT = 0 THEN
        pr_log_action('SCORE_REJECTED', NULL, NULL,
                      'Enrollment ID ' || p_enrollment_id || ' not found');
        p_message := 'Rejected: enrollment ' || p_enrollment_id || ' not found';
    ELSE
        pr_log_action('SCORE', v_student_id, v_course_id,
                      'Enrollment ' || p_enrollment_id ||
                      ': old=' || NVL(TO_CHAR(v_old_score), 'none') ||
                      ', new=' || v_score);
        p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';
    END IF;
END pr_record_score;
/

-- ---------------------------------------------------------------------
-- 2.5 pr_recalculate_gpa (R7)
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN  NUMBER,
    p_old_gpa    OUT NUMBER,
    p_new_gpa    OUT NUMBER
) IS
    v_avg NUMBER;
BEGIN
    SELECT gpa
      INTO p_old_gpa
      FROM students
     WHERE student_id = p_student_id;

    v_avg := fn_student_average(p_student_id);

    -- No graded course: return current GPA, change nothing
    IF v_avg IS NULL THEN
        p_new_gpa := p_old_gpa;
        RETURN;
    END IF;

    p_new_gpa := ROUND(v_avg / 25, 2);   -- R7: REPLACE with your rule

    IF p_old_gpa IS NULL OR p_new_gpa <> p_old_gpa THEN
        UPDATE students
           SET gpa = p_new_gpa
         WHERE student_id = p_student_id;

        pr_log_action('GPA_UPDATE', p_student_id, NULL,
                      'old=' || NVL(TO_CHAR(p_old_gpa), 'none') ||
                      ', new=' || p_new_gpa);
    END IF;
END pr_recalculate_gpa;
/

-- =====================================================================
-- TESTS (everything is rolled back at the end)
-- =====================================================================
DECLARE
    v_msg  VARCHAR2(500);
    v_old  NUMBER;
    v_new  NUMBER;
BEGIN
    -- 2.3 enroll: one attempt (result depends on fn_can_enroll rules)
    pr_enroll_student(1001, 104, v_msg);
    DBMS_OUTPUT.PUT_LINE('Enroll 1       : ' || v_msg);
    pr_enroll_student(1001, 101, v_msg);   -- already enrolled -> expect rejection
    DBMS_OUTPUT.PUT_LINE('Enroll 2       : ' || v_msg);

    -- 2.4 record score
    pr_record_score(98, 87.3, v_msg);      -- valid, ID 98 has no score yet
    DBMS_OUTPUT.PUT_LINE('Score valid    : ' || v_msg);
    pr_record_score(98, 105, v_msg);       -- out of range
    DBMS_OUTPUT.PUT_LINE('Score invalid  : ' || v_msg);
    pr_record_score(99999, 80, v_msg);     -- nonexistent enrollment
    DBMS_OUTPUT.PUT_LINE('Score no ID    : ' || v_msg);

    -- 2.5 GPA
    pr_recalculate_gpa(1001, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('GPA 1001       : old=' || v_old || ' new=' || v_new);

    ROLLBACK;
END;
/


Result:
* 2.2: a variable holding 87.3 contains 87.5 after the call (`Before: 87.3`, `After : 87.5`).
* 2.3: a valid request returns `Enrolled: [name] in [code]` and logs `ENROLL`. An invalid one inserts nothing, logs `ENROLL_REJECTED` and returns `Rejected:student not active
* 2.4: a valid score returns `Score saved: 87.5 (B)`. A score of 105 and an unknown enrollment ID are both rejected and logged as `SCORE_REJECTED`.
* 2.5: a changed GPA is updated and logged as `GPA_UPDATE`. A student with no graded course keeps the same GPA.
* Actual: GPA 1001       : old=3.8 new=3.57

### PHASE 3: Batch Processing and Reports with Cursors (`04_batch_reports.sql`)

#### 3.1 `pr_recalculate_all_gpas`, 3.2 `pr_course_report`

```sql
-- PHASE 3: BATCH PROCESSING AND REPORTS WITH CURSORS

SET SERVEROUTPUT ON SIZE UNLIMITED

-- ---------------------------------------------------------------------
-- 3.1 pr_recalculate_all_gpas
-- Students with fewer than p_min_graded graded courses are skipped and
-- counted in neither OUT parameter.
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN  NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
) IS
    v_graded NUMBER;
    v_old    NUMBER;
    v_new    NUMBER;
BEGIN
    p_changed   := 0;
    p_unchanged := 0;

    FOR s IN (SELECT student_id
                FROM students
               WHERE status = 'Active'
               ORDER BY student_id) LOOP

        SELECT COUNT(*)
          INTO v_graded
          FROM enrollments
         WHERE student_id = s.student_id
           AND grade IS NOT NULL;

        IF v_graded >= p_min_graded THEN
            pr_recalculate_gpa(s.student_id, v_old, v_new);

            IF NVL(v_old, -1) <> NVL(v_new, -1) THEN
                p_changed := p_changed + 1;
            ELSE
                p_unchanged := p_unchanged + 1;
            END IF;
        END IF;
    END LOOP;
END pr_recalculate_all_gpas;
/


DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Default (min 1)  : changed=' || v_changed ||
                         ', unchanged=' || v_unchanged);
    ROLLBACK;

    pr_recalculate_all_gpas(p_min_graded => 3,
                            p_changed    => v_changed,
                            p_unchanged  => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Named (min 3)    : changed=' || v_changed ||
                         ', unchanged=' || v_unchanged);
    ROLLBACK;
END;
/

-- ---------------------------------------------------------------------
-- 3.2 pr_course_report
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
) IS
    -- Outer explicit cursor: courses of the department (NULL = all)
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name, instructor
          FROM courses
         WHERE p_department IS NULL
            OR department = p_department
         ORDER BY course_code;

    -- Inner cursor with a parameter: enrollments of one course
    CURSOR c_enr (p_course_id NUMBER) IS
        SELECT enrollment_id, score, grade
          FROM enrollments
         WHERE course_id = p_course_id;

    v_course     c_courses%ROWTYPE;

    v_graded     NUMBER;
    v_sum        NUMBER;
    v_a          NUMBER;
    v_b          NUMBER;
    v_c          NUMBER;
    v_d          NUMBER;
    v_f          NUMBER;
    v_avg        NUMBER;

    t_courses    NUMBER := 0;
    t_graded     NUMBER := 0;
    t_sum        NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== COURSE REPORT: ' ||
                         NVL(p_department, 'All departments') || ' ===');

    OPEN c_courses;
    LOOP
        FETCH c_courses INTO v_course;
        EXIT WHEN c_courses%NOTFOUND;

        v_graded := 0; v_sum := 0;
        v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;

        FOR e IN c_enr(v_course.course_id) LOOP
            IF e.grade IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_sum    := v_sum + NVL(e.score, 0);
                v_a := v_a + CASE UPPER(e.grade) WHEN 'A' THEN 1 ELSE 0 END;
                v_b := v_b + CASE UPPER(e.grade) WHEN 'B' THEN 1 ELSE 0 END;
                v_c := v_c + CASE UPPER(e.grade) WHEN 'C' THEN 1 ELSE 0 END;
                v_d := v_d + CASE UPPER(e.grade) WHEN 'D' THEN 1 ELSE 0 END;
                v_f := v_f + CASE UPPER(e.grade) WHEN 'F' THEN 1 ELSE 0 END;
            END IF;
        END LOOP;

        IF v_graded > 0 THEN
            v_avg := ROUND(v_sum / v_graded, 2);
        ELSE
            v_avg := NULL;
        END IF;

        DBMS_OUTPUT.PUT_LINE(v_course.course_code || ' - ' || v_course.course_name);
        DBMS_OUTPUT.PUT_LINE('   Instructor : ' || v_course.instructor);
        DBMS_OUTPUT.PUT_LINE('   Seats left : ' || fn_seats_left(v_course.course_id));
        DBMS_OUTPUT.PUT_LINE('   Graded     : ' || v_graded ||
                             '   Average: ' || NVL(TO_CHAR(v_avg), 'n/a'));
        DBMS_OUTPUT.PUT_LINE('   Grades     : A=' || v_a || ' B=' || v_b ||
                             ' C=' || v_c || ' D=' || v_d || ' F=' || v_f);

        t_courses := t_courses + 1;
        t_graded  := t_graded + v_graded;
        t_sum     := t_sum + v_sum;
    END LOOP;
    CLOSE c_courses;

    DBMS_OUTPUT.PUT_LINE('--- TOTAL (' || NVL(p_department, 'All departments') ||
                         '): ' || t_courses || ' courses, ' || t_graded ||
                         ' graded, average ' ||
                         CASE WHEN t_graded > 0
                              THEN TO_CHAR(ROUND(t_sum / t_graded, 2))
                              ELSE 'n/a' END);
    DBMS_OUTPUT.PUT_LINE(' ');
END pr_course_report;
/

-- Tests: positional, named, and no argument
BEGIN
    pr_course_report('Computer Science');          -- positional
    pr_course_report(p_department => 'English');   -- named
    pr_course_report;                              -- all departments
END;
/
```

Result:
* 3.1: the procedure is called once with the default and once with `p_min_graded => 3`. Each call prints the changed and unchanged counts, and a `ROLLBACK` after each call keeps the data identical for both runs.

Default (min 1)  : changed=6, unchanged=0
Named (min 3)    : changed=0, unchanged=05

* 3.2: the report prints, for each course, the code and name, instructor, seats left, number graded, average score and the grade distribution, then one department total line. It is called positionally for 'Computer Science', by name for 'English' and with no argument.
* Actual: 
=== COURSE REPORT: Computer Science ===
CS101 - Introduction to Programming
   Instructor : Dr. Johnson
   Seats left : 35
   Graded     : 3   Average: 90
   Grades     : A=2 B=1 C=0 D=0 F=0
CS201 - Database Management Systems
   Instructor : Dr. Smith
   Seats left : 30
   Graded     : 3   Average: 90.67
   Grades     : A=3 B=0 C=0 D=0 F=0
CS202 - PL/SQL Programming
   Instructor : Dr. Brown
   Seats left : 25
   Graded     : 1   Average: 72
   Grades     : A=0 B=0 C=1 D=0 F=0
CS301 - Data Structures
   Instructor : Dr. Wilson
   Seats left : 30
   Graded     : 2   Average: 82
   Grades     : A=0 B=2 C=0 D=0 F=0
CS302 - Web Development
   Instructor : Dr. Davis
   Seats left : 35
   Graded     : 1   Average: 85.5
   Grades     : A=0 B=1 C=0 D=0 F=0
CS401 - Algorithms
   Instructor : Dr. Miller
   Seats left : 25
   Graded     : 1   Average: 81.5
   Grades     : A=0 B=1 C=0 D=0 F=0
CS402 - Software Engineering
   Instructor : Dr. Garcia
   Seats left : 30
   Graded     : 0   Average: n/a
   Grades     : A=0 B=0 C=0 D=0 F=0
CS403 - Computer Networks
   Instructor : Dr. Martinez
   Seats left : 28
   Graded     : 0   Average: n/a
   Grades     : A=0 B=0 C=0 D=0 F=0
CS404 - Operating Systems
   Instructor : Dr. Anderson
   Seats left : 30
   Graded     : 0   Average: n/a
   Grades     : A=0 B=0 C=0 D=0 F=0
CS501 - Machine Learning
   Instructor : Dr. Thomas
   Seats left : 20
   Graded     : 0   Average: n/a
   Grades     : A=0 B=0 C=0 D=0 F=0
--- TOTAL (Computer Science): 10 courses, 11 graded, average 85.91
 
=== COURSE REPORT: English ===
ENG101 - English Composition
   Instructor : Dr. Martin
   Seats left : 35
   Graded     : 0   Average: n/a
   Grades     : A=0 B=0 C=0 D=0 F=0
--- TOTAL (English): 1 courses, 0 graded, average n/a
 
=== COURSE REPORT: All departments ===
BUS101 - Business Communication
   Instructor : Dr. Jackson
   Seats left : 40
   Graded     : 0   Average: n/a
   Grades     : A=0 B=0 C=0 D=0 F=0
CS101 - Introduction to Programming
   Instructor : Dr. Johnson
   Seats left : 35
   Graded     : 3   Average: 90
   Grades     : A=2 B=1 C=0 D=0 F=0
CS201 - Database Management Systems
   Instructor : Dr. Smith
   Seats left : 30
   Graded     : 3   Average: 90.67
   Grades     : A=3 B=0 C=0 D=0 F=0
CS202 - PL/SQL Programming
   Instructor : Dr. Brown
   Seats left : 25
   Graded     : 1   Average: 72
   Grades     : A=0 B=0 C=1 D=0 F=0
CS301 - Data Structures
   Instructor : Dr. Wilson
   Seats left : 30
   Graded     : 2   Average: 82
   Grades     : A=0 B=2 C=0 D=0 F=0
CS302 - Web Development
   Instructor : Dr. Davis
   Seats left : 35
   Graded     : 1   Average: 85.5
   Grades     : A=0 B=1 C=0 D=0 F=0
CS401 - Algorithms
   Instructor : Dr. Miller
   Seats left : 25
   Graded     : 1   Average: 81.5
   Grades     : A=0 B=1 C=0 D=0 F=0
CS402 - Software Engineering
   Instructor : Dr. Garcia
   Seats left : 30
   Graded     : 0   Average: n/a
   Grades     : A=0 B=0 C=0 D=0 F=0
CS403 - Computer Networks
   Instructor : Dr. Martinez
   Seats left : 28
   Graded     : 0   Average: n/a
   Grades     : A=0 B=0 C=0 D=0 F=0
CS404 - Operating Systems
   Instructor : Dr. Anderson
   Seats left : 30
   Graded     : 0   Average: n/a
   Grades     : A=0 B=0 C=0 D=0 F=0
CS501 - Machine Learning
   Instructor : Dr. Thomas
   Seats left : 20
   Graded     : 0   Average: n/a
   Grades     : A=0 B=0 C=0 D=0 F=0
ENG101 - English Composition
   Instructor : Dr. Martin
   Seats left : 35
   Graded     : 0   Average: n/a
   Grades     : A=0 B=0 C=0 D=0 F=0
MATH101 - Calculus I
   Instructor : Dr. Taylor
   Seats left : 40
   Graded     : 0   Average: n/a
   Grades     : A=0 B=0 C=0 D=0 F=0
MATH201 - Linear Algebra
   Instructor : Dr. Moore
   Seats left : 35
   Graded     : 0   Average: n/a
   Grades     : A=0 B=0 C=0 D=0 F=0
PSY101 - Introduction to Psychology
   Instructor : Dr. White
   Seats left : 45
   Graded     : 0   Average: n/a
   Grades     : A=0 B=0 C=0 D=0 F=0
--- TOTAL (All departments): 15 courses, 11 graded, average 85.91
 


### PHASE 4: Registration Day Integration Test (`05_registration_day_test.sql`)

#### Steps 1 to 7 in one anonymous block

```sql
-- =====================================================================
-- 05_registration_day_test.sql
-- PHASE 4: Registration day integration test

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200

DECLARE
    v_start_log   NUMBER;
    v_enr_before  NUMBER;
    v_msg         VARCHAR2(500);
    v_enr_id      NUMBER;
    v_old         NUMBER;
    v_new         NUMBER;
    v_score_b     NUMBER;
    v_score_a     NUMBER;
    v_n           NUMBER;

    PROCEDURE show (p_test IN VARCHAR2, p_request IN VARCHAR2,
                    p_actual IN VARCHAR2, p_expected IN VARCHAR2,
                    p_exact IN BOOLEAN DEFAULT FALSE) IS
        v_ok BOOLEAN;
    BEGIN
        IF p_exact THEN
            v_ok := UPPER(p_actual) = UPPER(p_expected);
        ELSE
            v_ok := UPPER(p_actual) LIKE UPPER(p_expected) || '%';
        END IF;
        DBMS_OUTPUT.PUT_LINE(RPAD(p_test, 4) || RPAD(p_request, 34) ||
                             'Actual: ' || p_actual);
        DBMS_OUTPUT.PUT_LINE(RPAD(' ', 38) || 'Expected: ' || p_expected ||
                             '   -> ' || CASE WHEN v_ok THEN 'PASS' ELSE 'DIFF' END);
    END show;
BEGIN
    -- Baselines for this run
    SELECT NVL(MAX(log_id), 0) INTO v_start_log FROM registrar_log;
    SELECT COUNT(*)            INTO v_enr_before FROM enrollments;
    DBMS_OUTPUT.PUT_LINE('Baseline: enrollments=' || v_enr_before ||
                         ', last log_id=' || v_start_log);


    -- Step 1: Test conditions
    -- ---------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== STEP 1: Test conditions ===');
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses  SET max_students = 3     WHERE course_id  = 115;
    DBMS_OUTPUT.PUT_LINE('Student 1049 -> Suspended, course 115 max_students -> 3');

    
    -- Step 2: Enrollment requests (cursor FOR loop over a query)
    -- -----------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== STEP 2: Enrollment requests ===');
    FOR r IN (
        SELECT 'T1' test_id, 1010 student_id, 103 course_id, 'Enrolled' expected FROM dual
        UNION ALL SELECT 'T2', 1001, 101, 'Rejected: ALREADY ENROLLED'    FROM dual
        UNION ALL SELECT 'T3', 1016, 110, 'Rejected: GPA TOO LOW'         FROM dual
        UNION ALL SELECT 'T4', 1049, 104, 'Rejected: STUDENT NOT ACTIVE'  FROM dual
        UNION ALL SELECT 'T5', 1020, 115, 'Rejected: COURSE FULL'         FROM dual
        UNION ALL SELECT 'T6', 9999, 101, 'Rejected: STUDENT NOT FOUND'   FROM dual
        UNION ALL SELECT 'T7', 1030, 999, 'Rejected: COURSE NOT FOUND'    FROM dual
    ) LOOP
        pr_enroll_student(r.student_id, r.course_id, v_msg);
        show(r.test_id, 'Enroll ' || r.student_id || ' in ' || r.course_id,
             v_msg, r.expected);
    END LOOP;

    -- Step 3: Scores
   -----------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== STEP 3: Scores ===');

    -- T8: enrollment id found with SQL, not typed
    SELECT MAX(enrollment_id) INTO v_enr_id
      FROM enrollments
     WHERE student_id = 1010 AND course_id = 103;
    pr_record_score(v_enr_id, 87.3, v_msg);
    show('T8', 'Score 87.3, 1010 in 103 (id ' || v_enr_id || ')',
         v_msg, 'Score saved: 87.5 (B)', TRUE);

    -- T9
    pr_record_score(3, 91.2, v_msg);
    show('T9', 'Score 91.2, enrollment 3', v_msg, 'Score saved: 91 (A)', TRUE);

    -- T10: must be rejected and the stored score must not change
    SELECT MAX(score) INTO v_score_b FROM enrollments WHERE enrollment_id = 5;
    pr_record_score(5, 105, v_msg);
    SELECT MAX(score) INTO v_score_a FROM enrollments WHERE enrollment_id = 5;
    show('T10', 'Score 105, enrollment 5', v_msg, 'Rejected');
    DBMS_OUTPUT.PUT_LINE(RPAD(' ', 38) || 'Score before=' ||
                         NVL(TO_CHAR(v_score_b), 'NULL') || ', after=' ||
                         NVL(TO_CHAR(v_score_a), 'NULL') || '   -> ' ||
                         CASE WHEN NVL(v_score_b, -1) = NVL(v_score_a, -1)
                              THEN 'unchanged (PASS)' ELSE 'CHANGED (DIFF)' END);

    -- T11
    pr_record_score(9999, 80, v_msg);
    show('T11', 'Score 80, enrollment 9999', v_msg, 'Rejected');

    -- Step 4: GPA
   ------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== STEP 4: GPA recalculation ===');
    pr_recalculate_gpa(1001, v_old, v_new);
    show('T12', 'Recalculate GPA of 1001',
         TO_CHAR(v_old, 'FM0.00') || ' -> ' || TO_CHAR(v_new, 'FM0.00'),
         '3.80 -> 3.57', TRUE);
    pr_recalculate_gpa(1010, v_old, v_new);
    show('T13', 'Recalculate GPA of 1010',
         TO_CHAR(v_old, 'FM0.00') || ' -> ' || TO_CHAR(v_new, 'FM0.00'),
         '2.80 -> 3.05', TRUE);


    -- Step 5: Report
  ---------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== STEP 5: Course report ===');
    pr_course_report('Computer Science');

    -- Step 6: Verification (log rows of this run, object status)
    ------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('=== STEP 6: Verification ===');
    DBMS_OUTPUT.PUT_LINE('T14 Log rows for this run (expected: ENROLL 1, ' ||
                         'ENROLL_REJECTED 6, SCORE 2, SCORE_REJECTED 2, GPA_UPDATE 2):');
    FOR l IN (SELECT action, COUNT(*) cnt
                FROM registrar_log
               WHERE log_id > v_start_log
               GROUP BY action
               ORDER BY action) LOOP
        DBMS_OUTPUT.PUT_LINE('      ' || RPAD(l.action, 18) || l.cnt);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Functions and procedures:');
    FOR o IN (SELECT object_name, object_type, status
                FROM user_objects
               WHERE object_type IN ('FUNCTION', 'PROCEDURE')
                 AND (object_name LIKE 'FN\_%' ESCAPE '\'
                   OR object_name LIKE 'PR\_%' ESCAPE '\')
               ORDER BY object_type, object_name) LOOP
        DBMS_OUTPUT.PUT_LINE('      ' || RPAD(o.object_type, 11) ||
                             RPAD(o.object_name, 26) || o.status);
    END LOOP;

    
    -- Step 7: Clean up
---------------------------------------------------------------
    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== STEP 7: After ROLLBACK ===');
    SELECT COUNT(*) INTO v_n FROM enrollments;
    DBMS_OUTPUT.PUT_LINE('T15 Enrollments rows : ' || v_n ||
                         ' (expected 75) -> ' ||
                         CASE WHEN v_n = 75 THEN 'PASS' ELSE 'DIFF' END);
    SELECT COUNT(*) INTO v_n FROM registrar_log WHERE log_id > v_start_log;
    DBMS_OUTPUT.PUT_LINE('    Test rows in log : ' || v_n ||
                         ' (expected 0) -> ' ||
                         CASE WHEN v_n = 0 THEN 'PASS' ELSE 'DIFF' END);
END;
/

-- Independent SQL proof after the block (run after the ROLLBACK):
SELECT COUNT(*) AS enrollment_rows FROM enrollments;                    -- 75
SELECT status FROM students WHERE student_id = 1049;                    -- restored
SELECT max_students FROM courses WHERE course_id = 115;                 -- restored
SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_type IN ('FUNCTION', 'PROCEDURE')
   AND status <> 'VALID';                                               -- no rows
```

Result: the block prints one line per test with the actual result, the expected result and `PASS` or `DIFF`, then the course report, the log counts per action and the object status list, and ends with the `ROLLBACK` checks.
=== STEP 1: Test conditions ===
Student 1049 -> Suspended, course 115 max_students -> 3
=== STEP 2: Enrollment requests ===
T1  Enroll 1010 in 103                Actual: Rejected: student not active
                                      Expected: Enrolled   -> DIFF
T2  Enroll 1001 in 101                Actual: Rejected: student not active
                                      Expected: Rejected: ALREADY ENROLLED   -> DIFF
T3  Enroll 1016 in 110                Actual: Rejected: student not active
                                      Expected: Rejected: GPA TOO LOW   -> DIFF
T4  Enroll 1049 in 104                Actual: Rejected: student not active
                                      Expected: Rejected: STUDENT NOT ACTIVE   -> PASS
T5  Enroll 1020 in 115                Actual: Rejected: student not active
                                      Expected: Rejected: COURSE FULL   -> DIFF
T6  Enroll 9999 in 101                Actual: Rejected: student not found
                                      Expected: Rejected: STUDENT NOT FOUND   -> PASS
T7  Enroll 1030 in 999                Actual: Rejected: student not active
                                      Expected: Rejected: COURSE NOT FOUND   -> DIFF

=== STEP 3: Scores ===
T8  Score 87.3, 1010 in 103 (id )     Actual: Rejected: enrollment  not found
                                      Expected: Score saved: 87.5 (B)   -> DIFF
T9  Score 91.2, enrollment 3          Actual: Rejected: enrollment 3 not found
                                      Expected: Score saved: 91 (A)   -> DIFF
T10 Score 105, enrollment 5           Actual: Rejected: score must be between 0 and 100
                                      Expected: Rejected   -> PASS
                                      Score before=NULL, after=NULL   -> unchanged (PASS)
T11 Score 80, enrollment 9999         Actual: Rejected: enrollment 9999 not found
                                      Expected: Rejected   -> PASS

=== STEP 4: GPA recalculation ===
T12 Recalculate GPA of 1001           Actual: 3.80 -> 3.61
                                      Expected: 3.80 -> 3.57   -> DIFF
T13 Recalculate GPA of 1010           Actual: 2.80 -> 2.80
                                      Expected: 2.80 -> 3.05   -> DIFF

=== STEP 5: Course report ===
=== COURSE REPORT: Computer Science ===
CS101 - Introduction to Programming
   Instructor : Dr. Johnson
   Seats left : 35
   Graded     : 3   Average: 90
   Grades     : A=2 B=1 C=0 D=0 F=0
CS201 - Database Management Systems
   Instructor : Dr. Smith
   Seats left : 30
   Graded     : 3   Average: 90.67
   Grades     : A=3 B=0 C=0 D=0 F=0
CS202 - PL/SQL Programming
   Instructor : Dr. Brown
   Seats left : 25
   Graded     : 1   Average: 72
   Grades     : A=0 B=0 C=1 D=0 F=0
CS301 - Data Structures
   Instructor : Dr. Wilson
   Seats left : 30
   Graded     : 2   Average: 82
   Grades     : A=0 B=2 C=0 D=0 F=0
CS302 - Web Development
   Instructor : Dr. Davis
   Seats left : 35
   Graded     : 1   Average: 85.5
   Grades     : A=0 B=1 C=0 D=0 F=0
CS401 - Algorithms
   Instructor : Dr. Miller
   Seats left : 25
   Graded     : 1   Average: 81.5
   Grades     : A=0 B=1 C=0 D=0 F=0
CS402 - Software Engineering
   Instructor : Dr. Garcia
   Seats left : 30
   Graded     : 0   Average: n/a
   Grades     : A=0 B=0 C=0 D=0 F=0
CS403 - Computer Networks
   Instructor : Dr. Martinez
   Seats left : 28
   Graded     : 0   Average: n/a
   Grades     : A=0 B=0 C=0 D=0 F=0
CS404 - Operating Systems
   Instructor : Dr. Anderson
   Seats left : 30
   Graded     : 0   Average: n/a
   Grades     : A=0 B=0 C=0 D=0 F=0
CS501 - Machine Learning
   Instructor : Dr. Thomas
   Seats left : 20
   Graded     : 0   Average: n/a
   Grades     : A=0 B=0 C=0 D=0 F=0
--- TOTAL (Computer Science): 10 courses, 11 graded, average 85.91
 
=== STEP 6: Verification ===
T14 Log rows for this run (expected: ENROLL 1, ENROLL_REJECTED 6, SCORE 2, SCORE_REJECTED 2, GPA_UPDATE 2):
      ENROLL_REJECTED   7
      GPA_UPDATE        1
      SCORE_REJECTED    4
Functions and procedures:
      FUNCTION   FN_CAN_ENROLL             VALID
      FUNCTION   FN_LETTER_GRADE           VALID
      FUNCTION   FN_SALARY_CATEGORY        VALID
      FUNCTION   FN_SEATS_LEFT             VALID
      FUNCTION   FN_STUDENT_AVERAGE        VALID
      FUNCTION   FN_STUDENT_NAME           VALID
      PROCEDURE  PR_COURSE_REPORT          VALID
      PROCEDURE  PR_ENROLL_STUDENT         VALID
      PROCEDURE  PR_LOG_ACTION             VALID
      PROCEDURE  PR_RECALCULATE_ALL_GPAS   VALID
      PROCEDURE  PR_RECALCULATE_GPA        VALID
      PROCEDURE  PR_RECORD_SCORE           VALID
      PROCEDURE  PR_ROUND_SCORE            VALID

=== STEP 7: After ROLLBACK ===
T15 Enrollments rows : 13 (expected 75) -> DIFF
    Test rows in log : 0 (expected 0) -> PASS

#### Differences from the expected results

T1 fails → T8 fails → T13 fails → T14 fails

And some enrollment test (T2, T3, T5, T7) are being terminated by student inactive before the procedure reaches the validation of the assignment.

The most important one is T15: my database contains 13 rows of enrollments instead of the expected 75. This indicates that my sample/initial data does not match the expected data set of the assignment.

### **Why a Plain SQL Baseline Matters**

The three queries in Phase 0 provide a snapshot of the database before anything is built or changed. After the module runs, running the same queries again shows exactly what changed. This makes it possible to verify the module using actual database results rather than assumptions or guesses.