--===========================================
-- ASSIGNMENT 3: CURSORS AND ADVANCED DATA PROCESSING
-- Students: David Iyera (ID: 28055) & Didace Rutaro Ngabonziza (ID: 26591)
--===========================================

SET SERVEROUTPUT ON;

--===========================================
-- SECTION A: RECAP OF PREVIOUS CHAPTERS
--===========================================

-- ===========================================
-- TASK A1: SQL Recap (Graded Students, 85+ Average)
-- Student: David Iyera & Didace Rutaro Ngabonziza | ID: 28055 & 26591
-- ===========================================
/* Plain SQL, no PL/SQL. We join STUDENTS to ENROLLMENTS, keep only rows that
   already have a score (WHERE e.score IS NOT NULL) so ungraded enrollments never
   enter the aggregate, then GROUP BY the student so COUNT/AVG/MAX work per
   student. HAVING filters the grouped averages (we can't use WHERE for an
   aggregate condition), and RANK() OVER (ORDER BY AVG(e.score) DESC) ranks the
   survivors, giving tied averages the same rank and skipping the next one, as
   RANK() always does. */
SELECT
    s.first_name || ' ' || s.last_name                AS student_name,
    COUNT(e.score)                                     AS graded_courses,
    ROUND(AVG(e.score), 1)                             AS avg_score,
    MAX(e.score)                                       AS highest_score,
    RANK() OVER (ORDER BY AVG(e.score) DESC)           AS score_rank
FROM students s
JOIN enrollments e ON e.student_id = s.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
HAVING AVG(e.score) >= 85
ORDER BY score_rank;

-- ===========================================
-- TASK A2: PL/SQL Fundamentals (No Cursors)
-- Student: David Iyera & Didace Rutaro Ngabonziza | ID: 28055 & 26591
-- ===========================================
/* This is the Chapter 2 approach: a numeric FOR loop (FOR v_course_id IN
   101..115) just counts from 101 to 115, it is not a cursor, so SELECT INTO is
   still allowed here. Inside the loop we run two separate SELECT INTO queries
   per course (one for the course details, one to COUNT its enrollments)
   because that is the only row-at-a-time tool this chapter gives us. We use
   %TYPE everywhere so the variables always match the column they came from.
   The CASE assigns a demand label from the fill rate, and three independent IF
   statements add one to the matching running counter (only one IF body can
   ever fire per course since the labels are mutually exclusive). */
DECLARE
    v_course_code    courses.course_code%TYPE;
    v_credits        courses.credits%TYPE;
    v_max_students   courses.max_students%TYPE;
    v_enrolled       NUMBER;
    v_fill_rate      NUMBER;
    v_demand_label   VARCHAR2(20);

    v_low_count      NUMBER := 0;
    v_moderate_count NUMBER := 0;
    v_high_count     NUMBER := 0;
BEGIN
    FOR v_course_id IN 101..115 LOOP
        SELECT course_code, credits, max_students
        INTO   v_course_code, v_credits, v_max_students
        FROM   courses
        WHERE  course_id = v_course_id;

        SELECT COUNT(*)
        INTO   v_enrolled
        FROM   enrollments
        WHERE  course_id = v_course_id;

        v_fill_rate := ROUND((v_enrolled / v_max_students) * 100, 1);

        CASE
            WHEN v_fill_rate < 20 THEN v_demand_label := 'Low Demand';
            WHEN v_fill_rate < 50 THEN v_demand_label := 'Moderate Demand';
            ELSE v_demand_label := 'High Demand';
        END CASE;

        IF v_demand_label = 'Low Demand' THEN
            v_low_count := v_low_count + 1;
        END IF;

        IF v_demand_label = 'Moderate Demand' THEN
            v_moderate_count := v_moderate_count + 1;
        END IF;

        IF v_demand_label = 'High Demand' THEN
            v_high_count := v_high_count + 1;
        END IF;

        DBMS_OUTPUT.PUT_LINE(v_course_code || ' | Credits: ' || v_credits ||
                              ' | Enrolled: ' || v_enrolled ||
                              ' | Fill Rate: ' || v_fill_rate || '% | ' || v_demand_label);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('-----------------------------------');
    DBMS_OUTPUT.PUT_LINE('Low Demand courses: ' || v_low_count);
    DBMS_OUTPUT.PUT_LINE('Moderate Demand courses: ' || v_moderate_count);
    DBMS_OUTPUT.PUT_LINE('High Demand courses: ' || v_high_count);
END;
/

--===========================================
-- SECTION B: IMPLICIT CURSORS
--===========================================

-- ===========================================
-- TASK B1: SQL%ROWCOUNT and SQL%FOUND
-- Student: David Iyera & Didace Rutaro Ngabonziza | ID: 28055 & 26591
-- ===========================================
/* A single UPDATE does the whole job: the subquery on COURSES picks up every
   course_id that belongs to the Mathematics department, so we never hardcode
   an ID. SQL%FOUND tells us whether at least one row was touched, and
   SQL%ROWCOUNT (the implicit cursor's attributes for the UPDATE we just ran)
   gives us how many. We ROLLBACK right after so the schema is left exactly as
   the lab set it up for every other task; a COMMIT would instead have made
   the 'Completed' status change permanent in the database. */
BEGIN
    UPDATE enrollments
    SET    status = 'Completed'
    WHERE  score IS NOT NULL
    AND    course_id IN (SELECT course_id FROM courses WHERE department = 'Mathematics');

    IF SQL%FOUND THEN
        DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT || ' enrollment(s) marked as Completed');
    ELSE
        DBMS_OUTPUT.PUT_LINE('No enrollments updated');
    END IF;

    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Changes rolled back');
    -- COMMIT would have made the status change permanent instead of undoing it.
END;
/

-- ===========================================
-- TASK B2: SQL%NOTFOUND
-- Student: David Iyera & Didace Rutaro Ngabonziza | ID: 28055 & 26591
-- ===========================================
/* Two separate runs of the same block, only the course_id literal changes
   between them, so the first run proves the "not found" branch and the second
   proves the "found and removed" branch. SQL%NOTFOUND reports on the implicit
   cursor behind the DELETE we just issued. Each run ends in its own ROLLBACK
   so neither run permanently removes a real enrollment row. */

-- Run 1: student 1050, course 999 (no such enrollment exists)
DECLARE
    v_student_id enrollments.student_id%TYPE := 1050;
    v_course_id  enrollments.course_id%TYPE  := 999;
BEGIN
    DELETE FROM enrollments
    WHERE  student_id = v_student_id
    AND    course_id  = v_course_id;

    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
    ELSE
        DBMS_OUTPUT.PUT_LINE('Enrollment removed');
    END IF;

    ROLLBACK;
END;
/

-- Run 2: student 1050, course 105 (enrollment should exist)
DECLARE
    v_student_id enrollments.student_id%TYPE := 1050;
    v_course_id  enrollments.course_id%TYPE  := 105;
BEGIN
    DELETE FROM enrollments
    WHERE  student_id = v_student_id
    AND    course_id  = v_course_id;

    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
    ELSE
        DBMS_OUTPUT.PUT_LINE('Enrollment removed');
    END IF;

    ROLLBACK;
END;
/
-- SQL%ISOPEN always returns FALSE for implicit cursors because Oracle opens,
-- executes and closes the implicit cursor automatically within the single
-- DELETE statement itself; by the time our PL/SQL code reaches the next line
-- to check %ISOPEN, that cursor has already been closed again, so it can
-- never be observed in an open state from inside the block.

--===========================================
-- SECTION C: EXPLICIT CURSORS AND CURSOR ATTRIBUTES
--===========================================

-- ===========================================
-- TASK C1: Explicit Cursor with OPEN-FETCH-CLOSE
-- Student: David Iyera & Didace Rutaro Ngabonziza | ID: 28055 & 26591
-- ===========================================
/* We declare the cursor once, declare a record variable of c_cohort%ROWTYPE so
   it always matches the cursor's SELECT list, then OPEN it, use a basic LOOP
   with FETCH and EXIT WHEN c_cohort%NOTFOUND, and CLOSE it when done. The
   running total and running count let us compute the cohort's average GPA
   ourselves inside the loop instead of calling AVG(), as the task asks. */
DECLARE
    CURSOR c_cohort IS
        SELECT student_id,
               first_name || ' ' || last_name AS full_name,
               email,
               gpa
        FROM   students
        WHERE  enrollment_date = DATE '2024-09-01'
        ORDER  BY gpa DESC;

    v_student    c_cohort%ROWTYPE;
    v_count      NUMBER := 0;
    v_gpa_total  NUMBER := 0;
BEGIN
    OPEN c_cohort;
    LOOP
        FETCH c_cohort INTO v_student;
        EXIT WHEN c_cohort%NOTFOUND;

        v_count    := v_count + 1;
        v_gpa_total := v_gpa_total + v_student.gpa;

        DBMS_OUTPUT.PUT_LINE(v_count || '. ' || v_student.full_name || ' (' || v_student.student_id ||
                              ') | ' || v_student.email || ' | GPA ' || ROUND(v_student.gpa, 1));
    END LOOP;
    CLOSE c_cohort;

    DBMS_OUTPUT.PUT_LINE('-----------------------------------');
    DBMS_OUTPUT.PUT_LINE('Total students: ' || v_count);
    IF v_count > 0 THEN
        DBMS_OUTPUT.PUT_LINE('Cohort average GPA: ' || ROUND(v_gpa_total / v_count, 2));
    END IF;
END;
/

-- ===========================================
-- TASK C2: Cursor Attributes
-- Student: David Iyera & Didace Rutaro Ngabonziza | ID: 28055 & 26591
-- ===========================================
/* %ISOPEN is checked three times: before OPEN (must be FALSE), right after
   OPEN (must be TRUE), and after CLOSE (FALSE again). The loop never keeps its
   own counter: it numbers each printed line with c_top_earners%ROWCOUNT (which
   increases by one on every successful FETCH) and also uses that same
   attribute to stop once five rows have been printed. */
DECLARE
    CURSOR c_top_earners IS
        SELECT first_name, last_name, salary
        FROM   employees
        ORDER  BY salary DESC;

    v_employee c_top_earners%ROWTYPE;
BEGIN
    DBMS_OUTPUT.PUT_LINE('Before OPEN, %ISOPEN = ' || CASE WHEN c_top_earners%ISOPEN THEN 'TRUE' ELSE 'FALSE' END);

    OPEN c_top_earners;
    DBMS_OUTPUT.PUT_LINE('After OPEN, %ISOPEN = ' || CASE WHEN c_top_earners%ISOPEN THEN 'TRUE' ELSE 'FALSE' END);

    LOOP
        FETCH c_top_earners INTO v_employee;
        EXIT WHEN c_top_earners%NOTFOUND OR c_top_earners%ROWCOUNT > 5;

        DBMS_OUTPUT.PUT_LINE(c_top_earners%ROWCOUNT || '. ' || v_employee.first_name || ' ' ||
                              v_employee.last_name || ' - RWF ' || v_employee.salary);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('%ROWCOUNT after the loop = ' || c_top_earners%ROWCOUNT);
    -- %ROWCOUNT after the loop is not the number of employees in the table
    -- because we deliberately stopped fetching as soon as the sixth FETCH
    -- pushed %ROWCOUNT past 5; the cursor never ran through the remaining
    -- rows, so this attribute only reflects how many rows we actually
    -- fetched, not how many exist in EMPLOYEES.

    CLOSE c_top_earners;
    DBMS_OUTPUT.PUT_LINE('After CLOSE, %ISOPEN = ' || CASE WHEN c_top_earners%ISOPEN THEN 'TRUE' ELSE 'FALSE' END);
END;
/

--===========================================
-- SECTION D: CURSOR FOR LOOPS AND CURSORS WITH PARAMETERS
--===========================================

-- ===========================================
-- TASK D1: Course Roster
-- Student: David Iyera & Didace Rutaro Ngabonziza | ID: 28055 & 26591
-- ===========================================
/* c_roster takes p_course_id as a parameter so the same cursor definition can
   be reused for each of the three courses; we drive it with a cursor FOR loop
   (no OPEN/FETCH/CLOSE needed, Oracle does that for us). The outer FOR loop
   walks a plain query over the three course IDs and looks up each course's
   name with SELECT INTO (a single row by course_id, so that is safe). Inside
   the roster loop we tell graded rows from ungraded ones with IS NULL and
   accumulate the running total/graded count/score sum ourselves. */
DECLARE
    CURSOR c_roster (p_course_id NUMBER) IS
        SELECT s.first_name || ' ' || s.last_name AS full_name,
               e.score,
               e.grade
        FROM   enrollments e
        JOIN   students s ON s.student_id = e.student_id
        WHERE  e.course_id = p_course_id
        ORDER  BY e.score DESC NULLS LAST;

    v_course_name courses.course_name%TYPE;
    v_total       NUMBER;
    v_graded      NUMBER;
    v_score_sum   NUMBER;
BEGIN
    FOR v_course IN (SELECT course_id FROM courses WHERE course_id IN (101, 103, 110) ORDER BY course_id) LOOP

        SELECT course_name INTO v_course_name FROM courses WHERE course_id = v_course.course_id;

        DBMS_OUTPUT.PUT_LINE('=== ' || v_course_name || ' (Course ' || v_course.course_id || ') ===');

        v_total     := 0;
        v_graded    := 0;
        v_score_sum := 0;

        FOR v_row IN c_roster(v_course.course_id) LOOP
            v_total := v_total + 1;

            IF v_row.score IS NULL THEN
                DBMS_OUTPUT.PUT_LINE(v_row.full_name || ' | Not graded');
            ELSE
                v_graded    := v_graded + 1;
                v_score_sum := v_score_sum + v_row.score;
                DBMS_OUTPUT.PUT_LINE(v_row.full_name || ' | ' || v_row.score || ' | ' || v_row.grade);
            END IF;
        END LOOP;

        IF v_total = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No students enrolled');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Students: ' || v_total || ' | Graded: ' || v_graded ||
                                  ' | Average score: ' ||
                                  CASE WHEN v_graded > 0 THEN TO_CHAR(ROUND(v_score_sum / v_graded, 1)) ELSE 'N/A' END);
        END IF;
        DBMS_OUTPUT.PUT_LINE(' ');
    END LOOP;
END;
/

-- ===========================================
-- TASK D2: Staff Above Their Department Average
-- Student: David Iyera & Didace Rutaro Ngabonziza | ID: 28055 & 26591
-- ===========================================
/* The outer cursor FOR loop walks DEPARTMENTS. For each department we first
   get its average salary with SELECT INTO (one aggregate row per department,
   so that is safe even though many employees feed it). If that average comes
   back NULL it means the department has no employees at all, so we print the
   required message and skip opening the inner cursor. Otherwise we open
   c_above_avg with two parameters (the department name and that average) and
   drive it with a cursor FOR loop, printing how far above average each
   listed employee is. */
DECLARE
    CURSOR c_above_avg (p_department VARCHAR2, p_min_salary NUMBER) IS
        SELECT first_name || ' ' || last_name AS full_name, salary
        FROM   employees
        WHERE  department = p_department
        AND    salary > p_min_salary
        ORDER  BY salary DESC;

    v_dept_avg     NUMBER;
    v_staff_count  NUMBER;
    v_total_listed NUMBER := 0;
BEGIN
    FOR v_dept IN (SELECT department_name FROM departments ORDER BY department_name) LOOP

        SELECT AVG(salary) INTO v_dept_avg
        FROM   employees
        WHERE  department = v_dept.department_name;

        IF v_dept_avg IS NULL THEN
            DBMS_OUTPUT.PUT_LINE('=== ' || v_dept.department_name || ' ===');
            DBMS_OUTPUT.PUT_LINE('No staff in this department');
        ELSE
            DBMS_OUTPUT.PUT_LINE('=== ' || v_dept.department_name || ' (avg salary: RWF ' ||
                                  ROUND(v_dept_avg, 2) || ') ===');

            v_staff_count := 0;
            FOR v_emp IN c_above_avg(v_dept.department_name, v_dept_avg) LOOP
                v_staff_count  := v_staff_count + 1;
                v_total_listed := v_total_listed + 1;
                DBMS_OUTPUT.PUT_LINE(v_emp.full_name || ' | RWF ' || v_emp.salary ||
                                      ' | +RWF ' || ROUND(v_emp.salary - v_dept_avg, 2) || ' above average');
            END LOOP;

            IF v_staff_count = 0 THEN
                DBMS_OUTPUT.PUT_LINE('No staff above the department average');
            END IF;
        END IF;
        DBMS_OUTPUT.PUT_LINE(' ');
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('-----------------------------------');
    DBMS_OUTPUT.PUT_LINE('Total employees listed: ' || v_total_listed);
END;
/

--===========================================
-- SECTION E: CURSOR VARIABLES
--===========================================

-- ===========================================
-- TASK E1: One Cursor, Three Reports
-- Student: David Iyera & Didace Rutaro Ngabonziza | ID: 28055 & 26591
-- ===========================================
/* v_cursor is a SYS_REFCURSOR, a cursor variable rather than a named cursor,
   so it can be OPENed FOR a different query depending on v_report. All three
   queries are written to return the same four columns in the same order
   (student_id, full name, gpa, enrollment_date) so one common FETCH loop can
   read any of them. The unknown branch never opens the cursor at all, it just
   prints the message. v_cursor%ROWCOUNT after the loop reports how many rows
   that particular run fetched, then we CLOSE the cursor variable. We run this
   block four times, changing only v_report, to produce all four required
   outputs. */

-- Run 1 of 4: HONOURS
DECLARE
    v_cursor SYS_REFCURSOR;
    v_report VARCHAR2(20) := 'HONOURS';

    v_student_id      students.student_id%TYPE;
    v_full_name       VARCHAR2(100);
    v_gpa             students.gpa%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;
    v_row_count       NUMBER;
BEGIN
    IF v_report = 'HONOURS' THEN
        OPEN v_cursor FOR
            SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
            FROM   students
            WHERE  gpa >= 3.7
            ORDER  BY gpa DESC;
    ELSIF v_report = 'PROBATION' THEN
        OPEN v_cursor FOR
            SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
            FROM   students
            WHERE  gpa < 3.0
            ORDER  BY gpa ASC;
    ELSIF v_report = 'NEW_INTAKE' THEN
        OPEN v_cursor FOR
            SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
            FROM   students
            WHERE  enrollment_date >= DATE '2024-09-01'
            ORDER  BY enrollment_date DESC;
    ELSE
        DBMS_OUTPUT.PUT_LINE('Unknown report type');
    END IF;

    IF v_report IN ('HONOURS', 'PROBATION', 'NEW_INTAKE') THEN
        DBMS_OUTPUT.PUT_LINE('=== ' || v_report || ' REPORT ===');
        LOOP
            FETCH v_cursor INTO v_student_id, v_full_name, v_gpa, v_enrollment_date;
            EXIT WHEN v_cursor%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE(v_student_id || ' | ' || v_full_name || ' | GPA ' ||
                                  ROUND(v_gpa, 1) || ' | Enrolled ' || TO_CHAR(v_enrollment_date, 'DD-MON-YYYY'));
        END LOOP;

        v_row_count := v_cursor%ROWCOUNT;
        CLOSE v_cursor;
        DBMS_OUTPUT.PUT_LINE('Rows returned: ' || v_row_count);
    END IF;
END;
/

-- Run 2 of 4: PROBATION
DECLARE
    v_cursor SYS_REFCURSOR;
    v_report VARCHAR2(20) := 'PROBATION';

    v_student_id      students.student_id%TYPE;
    v_full_name       VARCHAR2(100);
    v_gpa             students.gpa%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;
    v_row_count       NUMBER;
BEGIN
    IF v_report = 'HONOURS' THEN
        OPEN v_cursor FOR
            SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
            FROM   students
            WHERE  gpa >= 3.7
            ORDER  BY gpa DESC;
    ELSIF v_report = 'PROBATION' THEN
        OPEN v_cursor FOR
            SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
            FROM   students
            WHERE  gpa < 3.0
            ORDER  BY gpa ASC;
    ELSIF v_report = 'NEW_INTAKE' THEN
        OPEN v_cursor FOR
            SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
            FROM   students
            WHERE  enrollment_date >= DATE '2024-09-01'
            ORDER  BY enrollment_date DESC;
    ELSE
        DBMS_OUTPUT.PUT_LINE('Unknown report type');
    END IF;

    IF v_report IN ('HONOURS', 'PROBATION', 'NEW_INTAKE') THEN
        DBMS_OUTPUT.PUT_LINE('=== ' || v_report || ' REPORT ===');
        LOOP
            FETCH v_cursor INTO v_student_id, v_full_name, v_gpa, v_enrollment_date;
            EXIT WHEN v_cursor%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE(v_student_id || ' | ' || v_full_name || ' | GPA ' ||
                                  ROUND(v_gpa, 1) || ' | Enrolled ' || TO_CHAR(v_enrollment_date, 'DD-MON-YYYY'));
        END LOOP;

        v_row_count := v_cursor%ROWCOUNT;
        CLOSE v_cursor;
        DBMS_OUTPUT.PUT_LINE('Rows returned: ' || v_row_count);
    END IF;
END;
/

-- Run 3 of 4: NEW_INTAKE
DECLARE
    v_cursor SYS_REFCURSOR;
    v_report VARCHAR2(20) := 'NEW_INTAKE';

    v_student_id      students.student_id%TYPE;
    v_full_name       VARCHAR2(100);
    v_gpa             students.gpa%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;
    v_row_count       NUMBER;
BEGIN
    IF v_report = 'HONOURS' THEN
        OPEN v_cursor FOR
            SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
            FROM   students
            WHERE  gpa >= 3.7
            ORDER  BY gpa DESC;
    ELSIF v_report = 'PROBATION' THEN
        OPEN v_cursor FOR
            SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
            FROM   students
            WHERE  gpa < 3.0
            ORDER  BY gpa ASC;
    ELSIF v_report = 'NEW_INTAKE' THEN
        OPEN v_cursor FOR
            SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
            FROM   students
            WHERE  enrollment_date >= DATE '2024-09-01'
            ORDER  BY enrollment_date DESC;
    ELSE
        DBMS_OUTPUT.PUT_LINE('Unknown report type');
    END IF;

    IF v_report IN ('HONOURS', 'PROBATION', 'NEW_INTAKE') THEN
        DBMS_OUTPUT.PUT_LINE('=== ' || v_report || ' REPORT ===');
        LOOP
            FETCH v_cursor INTO v_student_id, v_full_name, v_gpa, v_enrollment_date;
            EXIT WHEN v_cursor%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE(v_student_id || ' | ' || v_full_name || ' | GPA ' ||
                                  ROUND(v_gpa, 1) || ' | Enrolled ' || TO_CHAR(v_enrollment_date, 'DD-MON-YYYY'));
        END LOOP;

        v_row_count := v_cursor%ROWCOUNT;
        CLOSE v_cursor;
        DBMS_OUTPUT.PUT_LINE('Rows returned: ' || v_row_count);
    END IF;
END;
/

-- Run 4 of 4: unknown report type
DECLARE
    v_cursor SYS_REFCURSOR;
    v_report VARCHAR2(20) := 'GRADUATING';

    v_student_id      students.student_id%TYPE;
    v_full_name       VARCHAR2(100);
    v_gpa             students.gpa%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;
    v_row_count       NUMBER;
BEGIN
    IF v_report = 'HONOURS' THEN
        OPEN v_cursor FOR
            SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
            FROM   students
            WHERE  gpa >= 3.7
            ORDER  BY gpa DESC;
    ELSIF v_report = 'PROBATION' THEN
        OPEN v_cursor FOR
            SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
            FROM   students
            WHERE  gpa < 3.0
            ORDER  BY gpa ASC;
    ELSIF v_report = 'NEW_INTAKE' THEN
        OPEN v_cursor FOR
            SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
            FROM   students
            WHERE  enrollment_date >= DATE '2024-09-01'
            ORDER  BY enrollment_date DESC;
    ELSE
        DBMS_OUTPUT.PUT_LINE('Unknown report type');
    END IF;

    IF v_report IN ('HONOURS', 'PROBATION', 'NEW_INTAKE') THEN
        DBMS_OUTPUT.PUT_LINE('=== ' || v_report || ' REPORT ===');
        LOOP
            FETCH v_cursor INTO v_student_id, v_full_name, v_gpa, v_enrollment_date;
            EXIT WHEN v_cursor%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE(v_student_id || ' | ' || v_full_name || ' | GPA ' ||
                                  ROUND(v_gpa, 1) || ' | Enrolled ' || TO_CHAR(v_enrollment_date, 'DD-MON-YYYY'));
        END LOOP;

        v_row_count := v_cursor%ROWCOUNT;
        CLOSE v_cursor;
        DBMS_OUTPUT.PUT_LINE('Rows returned: ' || v_row_count);
    END IF;
END;
/

--===========================================
-- SECTION F: FOR UPDATE AND WHERE CURRENT OF
--===========================================

-- ===========================================
-- TASK F1: Score Curve for Introduction to Programming
-- Student: David Iyera & Didace Rutaro Ngabonziza | ID: 28055 & 26591
-- ===========================================
/* c_low_scores is declared FOR UPDATE OF score, grade, which locks exactly the
   rows it selects the moment the cursor opens. We drive it with a cursor FOR
   loop and, for every row, add 3 points (capped at 100 with LEAST) and
   recompute the letter grade with the same scale from Assignment 2. The
   UPDATE then targets WHERE CURRENT OF c_low_scores, which updates precisely
   the row the loop is currently positioned on, no WHERE condition needed. We
   ROLLBACK at the end so course 101's real data is unaffected. */
DECLARE
    CURSOR c_low_scores IS
        SELECT enrollment_id, student_id, score, grade
        FROM   enrollments
        WHERE  course_id = 101
        AND    score IS NOT NULL
        AND    score < 80
        FOR UPDATE OF score, grade;

    v_old_score NUMBER;
    v_new_score NUMBER;
    v_old_grade VARCHAR2(2);
    v_new_grade VARCHAR2(2);
    v_count     NUMBER := 0;
BEGIN
    FOR v_row IN c_low_scores LOOP
        v_old_score := v_row.score;
        v_old_grade := v_row.grade;

        v_new_score := LEAST(v_row.score + 3, 100);

        CASE
            WHEN v_new_score >= 90 THEN v_new_grade := 'A';
            WHEN v_new_score >= 80 THEN v_new_grade := 'B';
            WHEN v_new_score >= 70 THEN v_new_grade := 'C';
            WHEN v_new_score >= 60 THEN v_new_grade := 'D';
            ELSE v_new_grade := 'F';
        END CASE;

        UPDATE enrollments
        SET    score = v_new_score, grade = v_new_grade
        WHERE  CURRENT OF c_low_scores;

        DBMS_OUTPUT.PUT_LINE('Student ' || v_row.student_id || ': ' || v_old_score || ' (' || v_old_grade ||
                              ') -> ' || v_new_score || ' (' || v_new_grade || ')');

        v_count := v_count + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('-----------------------------------');
    DBMS_OUTPUT.PUT_LINE('Enrollments curved: ' || v_count);

    ROLLBACK;
    -- FOR UPDATE protects against two sessions changing (or deleting) the same
    -- rows at the same time: as soon as the cursor opens, Oracle locks every
    -- row it selected, so no other session can update or delete them until we
    -- are done, which is exactly what WHERE CURRENT OF relies on to be safe.
    -- Those row locks are released only when the current transaction ends,
    -- here that is this ROLLBACK (a COMMIT would release them too).
END;
/

--===========================================
-- SECTION G: COMBINED CHALLENGE
--===========================================

-- ===========================================
-- TASK G1: Computer Science Course Performance Report
-- Student: David Iyera & Didace Rutaro Ngabonziza | ID: 28055 & 26591
-- ===========================================
/* c_cs_courses is the explicit outer cursor: we OPEN it, FETCH in a basic
   LOOP with EXIT WHEN %NOTFOUND, and CLOSE it, exactly as C1 required. For
   each course we run the parameterized c_enrollments cursor with a cursor FOR
   loop (first pass) to build the enrolled/graded/min/max/avg figures entirely
   by accumulating in variables, no separate aggregate SELECT. Once we know
   that course's average, we run c_enrollments a second time (cursors can be
   reopened by a fresh FOR loop) to list the students who scored below it,
   since we could not know who was "below average" until the first pass
   finished. The CASE labels each course, and running variables across courses
   track the summary figures printed after the outer loop closes. */
DECLARE
    CURSOR c_cs_courses IS
        SELECT course_id, course_code, course_name, instructor, max_students
        FROM   courses
        WHERE  department = 'Computer Science'
        ORDER  BY course_code;

    CURSOR c_enrollments (p_course_id NUMBER) IS
        SELECT s.first_name || ' ' || s.last_name AS full_name, e.score
        FROM   enrollments e
        JOIN   students s ON s.student_id = e.student_id
        WHERE  e.course_id = p_course_id;

    v_course c_cs_courses%ROWTYPE;

    v_enrolled  NUMBER;
    v_graded    NUMBER;
    v_min_score NUMBER;
    v_max_score NUMBER;
    v_score_sum NUMBER;
    v_avg_score NUMBER;
    v_label     VARCHAR2(20);

    v_course_count     NUMBER := 0;
    v_best_course_name VARCHAR2(100);
    v_best_avg         NUMBER := -1;
    v_total_below_avg  NUMBER := 0;
BEGIN
    OPEN c_cs_courses;
    LOOP
        FETCH c_cs_courses INTO v_course;
        EXIT WHEN c_cs_courses%NOTFOUND;

        v_enrolled  := 0;
        v_graded    := 0;
        v_min_score := NULL;
        v_max_score := NULL;
        v_score_sum := 0;

        FOR v_row IN c_enrollments(v_course.course_id) LOOP
            v_enrolled := v_enrolled + 1;

            IF v_row.score IS NOT NULL THEN
                v_graded    := v_graded + 1;
                v_score_sum := v_score_sum + v_row.score;

                IF v_min_score IS NULL OR v_row.score < v_min_score THEN
                    v_min_score := v_row.score;
                END IF;
                IF v_max_score IS NULL OR v_row.score > v_max_score THEN
                    v_max_score := v_row.score;
                END IF;
            END IF;
        END LOOP;

        IF v_graded > 0 THEN
            v_avg_score := ROUND(v_score_sum / v_graded, 1);
        ELSE
            v_avg_score := NULL;
        END IF;

        CASE
            WHEN v_avg_score IS NULL THEN v_label := 'No results yet';
            WHEN v_avg_score >= 85   THEN v_label := 'Strong';
            WHEN v_avg_score >= 75   THEN v_label := 'Satisfactory';
            ELSE v_label := 'Needs Attention';
        END CASE;

        DBMS_OUTPUT.PUT_LINE('=== ' || v_course.course_code || ' - ' || v_course.course_name || ' ===');
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_course.instructor);
        DBMS_OUTPUT.PUT_LINE('Enrolled: ' || v_enrolled || ' / ' || v_course.max_students);
        DBMS_OUTPUT.PUT_LINE('Graded: ' || v_graded ||
                              ' | Min: ' || NVL(TO_CHAR(v_min_score), 'N/A') ||
                              ' | Max: ' || NVL(TO_CHAR(v_max_score), 'N/A') ||
                              ' | Avg: ' || NVL(TO_CHAR(v_avg_score), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('Label: ' || v_label);

        IF v_graded > 0 THEN
            DBMS_OUTPUT.PUT_LINE('Below average:');
            FOR v_row IN c_enrollments(v_course.course_id) LOOP
                IF v_row.score IS NOT NULL AND v_row.score < v_avg_score THEN
                    DBMS_OUTPUT.PUT_LINE('  - ' || v_row.full_name || ' (' || v_row.score || ')');
                    v_total_below_avg := v_total_below_avg + 1;
                END IF;
            END LOOP;
        END IF;

        DBMS_OUTPUT.PUT_LINE(' ');

        v_course_count := v_course_count + 1;
        IF v_avg_score IS NOT NULL AND v_avg_score > v_best_avg THEN
            v_best_avg         := v_avg_score;
            v_best_course_name := v_course.course_name;
        END IF;
    END LOOP;
    CLOSE c_cs_courses;

    DBMS_OUTPUT.PUT_LINE('===== SUMMARY =====');
    DBMS_OUTPUT.PUT_LINE('Courses processed: ' || v_course_count);
    IF v_best_course_name IS NOT NULL THEN
        DBMS_OUTPUT.PUT_LINE('Highest average course: ' || v_best_course_name || ' (' || v_best_avg || ')');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Highest average course: none graded yet');
    END IF;
    DBMS_OUTPUT.PUT_LINE('Total below-average students found: ' || v_total_below_avg);
END;
/

--DONE & COMPLETED BY: David Iyera (28055) & Didace Rutaro Ngabonziza (26591).
