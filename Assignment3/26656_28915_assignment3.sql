SET SERVEROUTPUT ON;

-- ===========================================
-- TASK A1: SQL Recap - High Achievers Ranked
-- Student: [Yves Rene Ishimwe Murasira - 26656] | ID: [26656_28915]
-- ===========================================
-- Approach: joins STUDENTS to ENROLLMENTS, keeps only graded enrollments
-- (score IS NOT NULL), groups per student to get graded-course count,
-- average and highest score, filters to average >= 85 with HAVING, and adds
-- RANK() OVER (ORDER BY average score DESC) as a window function so ties
-- share a rank.
SELECT s.first_name || ' ' || s.last_name AS full_name,
       COUNT(e.enrollment_id)             AS graded_courses,
       ROUND(AVG(e.score), 1)             AS avg_score,
       MAX(e.score)                       AS highest_score,
       RANK() OVER (ORDER BY AVG(e.score) DESC) AS score_rank
FROM   students s
JOIN   enrollments e ON e.student_id = s.student_id
WHERE  e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
HAVING AVG(e.score) >= 85
ORDER BY score_rank;

-- ===========================================
-- TASK A2: PL/SQL Fundamentals (no cursors) - Course Fill Rate
-- Student: [Yves Rene Ishimwe Murasira - 26656] | ID: [26656_28915]
-- ===========================================
-- Approach: a numeric FOR loop walks course_id 101 to 115; each iteration
-- uses two separate SELECT INTO statements (one per table) with %TYPE
-- variables, since this task deliberately avoids cursors. Fill rate is
-- enrolled / max_students * 100, labeled with a CASE, and three IF
-- statements keep running counts per label.
DECLARE
    v_course_code    courses.course_code%TYPE;
    v_credits        courses.credits%TYPE;
    v_max_students   courses.max_students%TYPE;
    v_enrolled       NUMBER;
    v_fill_rate      NUMBER;
    v_label          VARCHAR2(20);
    v_low            NUMBER := 0;
    v_moderate       NUMBER := 0;
    v_high           NUMBER := 0;
BEGIN
    FOR v_course_id IN 101..115 LOOP
        SELECT course_code, credits, max_students
        INTO   v_course_code, v_credits, v_max_students
        FROM   courses WHERE course_id = v_course_id;
 
        SELECT COUNT(*) INTO v_enrolled FROM enrollments WHERE course_id = v_course_id;
 
        v_fill_rate := ROUND(v_enrolled / v_max_students * 100, 1);
 
        CASE
            WHEN v_fill_rate < 20 THEN v_label := 'Low Demand';
            WHEN v_fill_rate < 50 THEN v_label := 'Moderate Demand';
            ELSE v_label := 'High Demand';
        END CASE;
 
        IF v_label = 'Low Demand' THEN
            v_low := v_low + 1;
        ELSIF v_label = 'Moderate Demand' THEN
            v_moderate := v_moderate + 1;
        ELSE
            v_high := v_high + 1;
        END IF;
 
        DBMS_OUTPUT.PUT_LINE(v_course_code || ' | Credits: ' || v_credits
            || ' | Enrolled: ' || v_enrolled || ' | Fill Rate: ' || v_fill_rate
            || '% | ' || v_label);
    END LOOP;
 
    DBMS_OUTPUT.PUT_LINE('Low Demand: ' || v_low);
    DBMS_OUTPUT.PUT_LINE('Moderate Demand: ' || v_moderate);
    DBMS_OUTPUT.PUT_LINE('High Demand: ' || v_high);
END;
/
 

  
-- ===========================================
-- TASK B1: Implicit Cursor - SQL%FOUND and SQL%ROWCOUNT
-- Student: [Yves Rene Ishimwe Murasira - 26656] | ID: [26656_28915]
-- ===========================================
-- Approach: a single UPDATE marks graded Mathematics enrollments as
-- Completed, finding the course IDs with a subquery instead of typing them.
-- Right after the UPDATE, the implicit cursor's SQL%FOUND and
-- SQL%ROWCOUNT attributes report what happened, then ROLLBACK undoes the
-- change so the shared schema stays untouched.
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
    -- COMMIT would have made the Completed status change permanent in the
    -- database instead of undoing it.
END;
/
 
-- ===========================================
-- TASK B2: Implicit Cursor - SQL%NOTFOUND
-- Student: [Yves Rene Ishimwe Murasira - 26656] | ID: [26656_28915]
-- ===========================================
-- Approach: declares v_student_id and v_course_id, runs a DELETE matching
-- both, and checks SQL%NOTFOUND to report whether a row was actually
-- removed. Run once with a non-matching pair (1050, 999) and once with a
-- matching pair (1050, 105); each run ends with ROLLBACK.
 
-- Run 1: student 1050, course 999 (expected: no match)
DECLARE
    v_student_id   students.student_id%TYPE := 1050;
    v_course_id    courses.course_id%TYPE   := 999;
BEGIN
    DELETE FROM enrollments
    WHERE  student_id = v_student_id AND course_id = v_course_id;
 
    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
    ELSE
        DBMS_OUTPUT.PUT_LINE('Enrollment removed');
    END IF;
 
    ROLLBACK;
END;
/
 
-- Run 2: student 1050, course 105 (expected: match, if that enrollment exists)
DECLARE
    v_student_id   students.student_id%TYPE := 1050;
    v_course_id    courses.course_id%TYPE   := 105;
BEGIN
    DELETE FROM enrollments
    WHERE  student_id = v_student_id AND course_id = v_course_id;
 
    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
    ELSE
        DBMS_OUTPUT.PUT_LINE('Enrollment removed');
    END IF;
 
    ROLLBACK;
END;
/
-- SQL%ISOPEN always returns FALSE for the implicit cursor because Oracle
-- opens and closes it automatically around each individual SQL statement;
-- by the time the next line of PL/SQL code runs, that implicit cursor has
-- already been closed, so %ISOPEN has nothing left open to report.
 

-- ===========================================
-- TASK C1: Explicit Cursor with OPEN-FETCH-CLOSE and %ROWTYPE
-- Student: [Yves Rene Ishimwe Murasira - 26656] | ID: [26656_28915]
-- ===========================================
-- Approach: declares an explicit cursor for the 2024-09-01 cohort ordered
-- by GPA descending, with a record variable of cursor_name%ROWTYPE. A basic
-- LOOP with FETCH and EXIT WHEN %NOTFOUND reads rows one at a time; the
-- running count and GPA total are kept in loop variables rather than a
-- separate AVG() query, and the cursor is explicitly CLOSEd afterward.
DECLARE
    CURSOR c_cohort IS
        SELECT student_id, first_name || ' ' || last_name AS full_name, email, gpa
        FROM   students
        WHERE  enrollment_date = DATE '2024-09-01'
        ORDER BY gpa DESC;
    v_student     c_cohort%ROWTYPE;
    v_count       NUMBER := 0;
    v_total_gpa   NUMBER := 0;
BEGIN
    OPEN c_cohort;
    LOOP
        FETCH c_cohort INTO v_student;
        EXIT WHEN c_cohort%NOTFOUND;
 
        v_count     := v_count + 1;
        v_total_gpa := v_total_gpa + v_student.gpa;
 
        DBMS_OUTPUT.PUT_LINE(v_count || '. ' || v_student.full_name || ' (' || v_student.student_id
            || ') | ' || v_student.email || ' | GPA ' || v_student.gpa);
    END LOOP;
    CLOSE c_cohort;
 
    DBMS_OUTPUT.PUT_LINE('Total Students: ' || v_count);
    IF v_count > 0 THEN
        DBMS_OUTPUT.PUT_LINE('Average GPA: ' || ROUND(v_total_gpa / v_count, 2));
    END IF;
END;
/


-- ===========================================
-- TASK C2: Cursor Attributes - %ISOPEN and %ROWCOUNT
-- Student: [Yves Rene Ishimwe Murasira - 26656] | ID: [26656_28915]
-- ===========================================
-- Approach: declares an explicit cursor over EMPLOYEES ordered by salary
-- descending and checks %ISOPEN before OPEN, right after OPEN, and after
-- CLOSE, to show the state changing. The FETCH loop uses %ROWCOUNT itself
-- (no separate counter variable) both to number each printed line and,
-- with EXIT WHEN %ROWCOUNT = 5, to stop after the top 5 earners.
DECLARE
    CURSOR c_emp IS
        SELECT * FROM employees ORDER BY salary DESC;
    v_emp   c_emp%ROWTYPE;
BEGIN
    DBMS_OUTPUT.PUT_LINE('Before OPEN - Is Open: '
        || CASE WHEN c_emp%ISOPEN THEN 'TRUE' ELSE 'FALSE' END);
 
    OPEN c_emp;
    DBMS_OUTPUT.PUT_LINE('After OPEN - Is Open: '
        || CASE WHEN c_emp%ISOPEN THEN 'TRUE' ELSE 'FALSE' END);
 
    LOOP
        FETCH c_emp INTO v_emp;
        EXIT WHEN c_emp%NOTFOUND;
 
        DBMS_OUTPUT.PUT_LINE(c_emp%ROWCOUNT || '. ' || v_emp.first_name || ' ' || v_emp.last_name
            || ' - RWF ' || v_emp.salary);
 
        EXIT WHEN c_emp%ROWCOUNT = 5;
    END LOOP;
 
    DBMS_OUTPUT.PUT_LINE('Final Row Count: ' || c_emp%ROWCOUNT);
    CLOSE c_emp;
    DBMS_OUTPUT.PUT_LINE('After CLOSE - Is Open: '
        || CASE WHEN c_emp%ISOPEN THEN 'TRUE' ELSE 'FALSE' END);
    -- %ROWCOUNT after the loop is not the number of employees in the table
    -- because the loop deliberately stops once %ROWCOUNT reaches 5 (EXIT
    -- WHEN c_emp%ROWCOUNT = 5); it only ever reflects how many rows have
    -- been fetched so far, not how many the cursor's query could return in
    -- total.
END;
/


-- ===========================================
-- TASK D1: Cursor with Parameter and Cursor FOR Loop - Course Roster
-- Student: [Yves Rene Ishimwe Murasira - 26656] | ID: [26656_28915]
-- ===========================================
-- Approach: declares one cursor with a p_course_id parameter, ordered by
-- score descending with NULLs last so ungraded students appear at the
-- bottom. An outer cursor FOR loop walks a small inline result set of the
-- three target course IDs (101, 103, 110) so the roster logic is written
-- once; for each course, an inner cursor FOR loop opens the parameterized
-- cursor and accumulates count/graded/total as it prints each row.
DECLARE
    CURSOR c_roster(p_course_id courses.course_id%TYPE) IS
        SELECT s.first_name || ' ' || s.last_name AS full_name, e.score, e.grade
        FROM   enrollments e
        JOIN   students s ON s.student_id = e.student_id
        WHERE  e.course_id = p_course_id
        ORDER BY e.score DESC NULLS LAST;
 
    v_course_name   courses.course_name%TYPE;
    v_count         NUMBER;
    v_graded        NUMBER;
    v_total         NUMBER;
BEGIN
    FOR v_target IN (SELECT 101 AS course_id FROM dual
                     UNION ALL SELECT 103 FROM dual
                     UNION ALL SELECT 110 FROM dual) LOOP
 
        SELECT course_name INTO v_course_name FROM courses WHERE course_id = v_target.course_id;
        DBMS_OUTPUT.PUT_LINE('=== ' || v_course_name || ' ===');
 
        v_count  := 0;
        v_graded := 0;
        v_total  := 0;
 
        FOR v_row IN c_roster(v_target.course_id) LOOP
            v_count := v_count + 1;
            IF v_row.score IS NULL THEN
                DBMS_OUTPUT.PUT_LINE(v_row.full_name || ' | Not graded');
            ELSE
                v_graded := v_graded + 1;
                v_total  := v_total + v_row.score;
                DBMS_OUTPUT.PUT_LINE(v_row.full_name || ' | ' || v_row.score || ' | ' || v_row.grade);
            END IF;
        END LOOP;
 
        IF v_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No students enrolled');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Students: ' || v_count || ' | Graded: ' || v_graded);
            IF v_graded > 0 THEN
                DBMS_OUTPUT.PUT_LINE('Average Score: ' || ROUND(v_total / v_graded, 1));
            END IF;
        END IF;
        DBMS_OUTPUT.PUT_LINE(' ');
    END LOOP;
END;
/


-- ===========================================
-- TASK D2: Nested Cursors with Parameters - Staff Above Department Average
-- Student: [Yves Rene Ishimwe Murasira - 26656] | ID: [26656_28915]
-- ===========================================
-- Approach: an outer cursor FOR loop walks every department. For each one,
-- a plain SELECT INTO computes its average salary, then an inner cursor
-- with two parameters (p_department, p_min_salary) is opened via a cursor
-- FOR loop, passing that department's average as the salary floor, and
-- prints each qualifying employee with how far above average they are. A
-- flag tracks whether any row was printed so 'No staff in this department'
-- can be shown for empty departments (including NULL average salary).
DECLARE
    CURSOR c_staff(p_department departments.department_name%TYPE, p_min_salary NUMBER) IS
        SELECT first_name || ' ' || last_name AS full_name, salary
        FROM   employees
        WHERE  department = p_department
        AND    salary > p_min_salary
        ORDER BY salary DESC;
 
    v_avg_salary      NUMBER;
    v_staff_found     BOOLEAN;
    v_total_listed    NUMBER := 0;
BEGIN
    FOR v_dept IN (SELECT department_name FROM departments ORDER BY department_name) LOOP
        SELECT AVG(salary) INTO v_avg_salary
        FROM   employees WHERE department = v_dept.department_name;
 
        DBMS_OUTPUT.PUT_LINE('=== ' || v_dept.department_name || ' (Avg Salary: '
            || NVL(TO_CHAR(ROUND(v_avg_salary, 2)), 'N/A') || ') ===');
 
        v_staff_found := FALSE;
 
        IF v_avg_salary IS NOT NULL THEN
            FOR v_emp IN c_staff(v_dept.department_name, v_avg_salary) LOOP
                v_staff_found  := TRUE;
                v_total_listed := v_total_listed + 1;
                DBMS_OUTPUT.PUT_LINE(v_emp.full_name || ' | RWF ' || v_emp.salary
                    || ' | +' || ROUND(v_emp.salary - v_avg_salary, 2) || ' above average');
            END LOOP;
        END IF;
 
        IF NOT v_staff_found THEN
            DBMS_OUTPUT.PUT_LINE('No staff in this department');
        END IF;
        DBMS_OUTPUT.PUT_LINE(' ');
    END LOOP;
 
    DBMS_OUTPUT.PUT_LINE('Total Employees Listed: ' || v_total_listed);
END;
/
 
-- ===========================================
-- TASK E1: Cursor Variable - One Cursor, Three Reports
-- Student: [Yves Rene Ishimwe Murasira - 26656] | ID: [26656_28915]
-- ===========================================
-- Approach: declares a SYS_REFCURSOR and a v_report switch. IF/ELSIF opens
-- the same cursor variable FOR a different query depending on v_report's
-- value, all four branches returning the same four columns so one common
-- FETCH loop can print any of them. %ROWCOUNT on the cursor variable
-- reports the row count after the loop, then the cursor is closed. Change
-- v_report below and re-run to test each of the four cases; capture all
-- four outputs for the pdf report.
DECLARE
    v_cursor   SYS_REFCURSOR;
    v_report   VARCHAR2(20) := 'HONOURS'; -- change to 'PROBATION', 'NEW_INTAKE', or any other value to test
    v_id       students.student_id%TYPE;
    v_name     VARCHAR2(100);
    v_gpa      students.gpa%TYPE;
    v_enroll   students.enrollment_date%TYPE;
BEGIN
    IF v_report = 'HONOURS' THEN
        OPEN v_cursor FOR
            SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
            FROM   students WHERE gpa >= 3.7 ORDER BY gpa DESC;
    ELSIF v_report = 'PROBATION' THEN
        OPEN v_cursor FOR
            SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
            FROM   students WHERE gpa < 3.0 ORDER BY gpa ASC;
    ELSIF v_report = 'NEW_INTAKE' THEN
        OPEN v_cursor FOR
            SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
            FROM   students WHERE enrollment_date >= DATE '2024-09-01' ORDER BY enrollment_date DESC;
    ELSE
        DBMS_OUTPUT.PUT_LINE('Unknown report type');
    END IF;
 
    IF v_report IN ('HONOURS', 'PROBATION', 'NEW_INTAKE') THEN
        DBMS_OUTPUT.PUT_LINE('=== ' || v_report || ' REPORT ===');
        LOOP
            FETCH v_cursor INTO v_id, v_name, v_gpa, v_enroll;
            EXIT WHEN v_cursor%NOTFOUND;
            DBMS_OUTPUT.PUT_LINE(v_id || ' | ' || v_name || ' | GPA ' || v_gpa
                || ' | ' || TO_CHAR(v_enroll, 'DD-MON-YYYY'));
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('Rows returned: ' || v_cursor%ROWCOUNT);
        CLOSE v_cursor;
    END IF;
END;
/


-- ===========================================
-- TASK F1: FOR UPDATE / WHERE CURRENT OF - Score Curve
-- Student: [Yves Rene Ishimwe Murasira - 26656] | ID: [26656_28915]
-- ===========================================
-- Approach: declares a cursor over course 101's graded enrollments scoring
-- below 80, with FOR UPDATE OF score, grade so those rows are locked for
-- the duration of the transaction. A cursor FOR loop applies the curve
-- (LEAST caps the new score at 100) and recalculates the grade with a
-- searched CASE, then UPDATE ... WHERE CURRENT OF changes exactly the row
-- just fetched without a separate WHERE condition. Ends with ROLLBACK so
-- the shared schema is unaffected.
DECLARE
    CURSOR c_curve IS
        SELECT enrollment_id, student_id, score, grade
        FROM   enrollments
        WHERE  course_id = 101 AND score IS NOT NULL AND score < 80
        FOR UPDATE OF score, grade;
 
    v_new_score   enrollments.score%TYPE;
    v_new_grade   enrollments.grade%TYPE;
    v_count       NUMBER := 0;
BEGIN
    FOR v_row IN c_curve LOOP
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
        WHERE  CURRENT OF c_curve;
 
        DBMS_OUTPUT.PUT_LINE('Student ' || v_row.student_id || ': ' || v_row.score
            || ' (' || v_row.grade || ') -> ' || v_new_score || ' (' || v_new_grade || ')');
 
        v_count := v_count + 1;
    END LOOP;
 
    DBMS_OUTPUT.PUT_LINE('Enrollments curved: ' || v_count);
    ROLLBACK;
    -- COMMIT would have made the curved scores and grades permanent instead
    -- of undoing them.
    -- FOR UPDATE protects against another session changing or deleting the
    -- same rows while this cursor is curving them (a lost-update race). The
    -- row locks it takes are released when the transaction ends, by COMMIT
    -- or ROLLBACK, not when the cursor itself is closed.
END;
/


-- ===========================================
-- TASK G1: Combined Challenge - CS Course Performance Report
-- Student: [Yves Rene Ishimwe Murasira - 26656] | ID: [26656_28915]
-- ===========================================
-- Approach: an explicit outer cursor (OPEN/FETCH/CLOSE) walks Computer
-- Science courses in course_code order. For each course, an inner
-- parameterized cursor is processed with a cursor FOR loop over that
-- course's enrollments; min/max/average/graded counts are accumulated by
-- hand inside that loop (no aggregate SQL), and each enrollment's name and
-- score are also captured into a small associative-array record so a
-- second pass can list students below the course average once it's known.
-- A searched CASE assigns the Strong/Satisfactory/Needs Attention/No
-- results yet label. Running totals across the outer loop produce the
-- summary at the end.
DECLARE
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name, instructor, max_students
        FROM   courses
        WHERE  department = 'Computer Science'
        ORDER BY course_code;
    v_course   c_courses%ROWTYPE;
 
    CURSOR c_enrollments(p_course_id courses.course_id%TYPE) IS
        SELECT e.score, s.first_name || ' ' || s.last_name AS full_name
        FROM   enrollments e
        JOIN   students s ON s.student_id = e.student_id
        WHERE  e.course_id = p_course_id;
 
    v_enrolled      NUMBER;
    v_graded        NUMBER;
    v_min_score     NUMBER;
    v_max_score     NUMBER;
    v_total_score   NUMBER;
    v_avg_score     NUMBER;
    v_label         VARCHAR2(20);
 
    v_courses_processed   NUMBER := 0;
    v_best_course_name    VARCHAR2(100);
    v_best_avg             NUMBER := -1;
    v_total_below_avg      NUMBER := 0;
 
    TYPE t_score_rec IS RECORD (full_name VARCHAR2(100), score NUMBER);
    TYPE t_score_tab IS TABLE OF t_score_rec INDEX BY PLS_INTEGER;
    v_scores   t_score_tab;
    v_idx      PLS_INTEGER;
BEGIN
    OPEN c_courses;
    LOOP
        FETCH c_courses INTO v_course;
        EXIT WHEN c_courses%NOTFOUND;
 
        v_enrolled    := 0;
        v_graded      := 0;
        v_min_score   := NULL;
        v_max_score   := NULL;
        v_total_score := 0;
        v_scores.DELETE;
        v_idx := 0;
 
        FOR v_enr IN c_enrollments(v_course.course_id) LOOP
            v_enrolled := v_enrolled + 1;
            v_idx := v_idx + 1;
            v_scores(v_idx).full_name := v_enr.full_name;
            v_scores(v_idx).score     := v_enr.score;
 
            IF v_enr.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_total_score := v_total_score + v_enr.score;
 
                IF v_min_score IS NULL OR v_enr.score < v_min_score THEN
                    v_min_score := v_enr.score;
                END IF;
                IF v_max_score IS NULL OR v_enr.score > v_max_score THEN
                    v_max_score := v_enr.score;
                END IF;
            END IF;
        END LOOP;
 
        DBMS_OUTPUT.PUT_LINE('=== ' || v_course.course_code || ' - ' || v_course.course_name || ' ===');
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_course.instructor);
        DBMS_OUTPUT.PUT_LINE('Enrolled: ' || v_enrolled || ' / ' || v_course.max_students);
        DBMS_OUTPUT.PUT_LINE('Graded: ' || v_graded);
 
        IF v_graded = 0 THEN
            v_label := 'No results yet';
            DBMS_OUTPUT.PUT_LINE('Label: ' || v_label);
        ELSE
            v_avg_score := v_total_score / v_graded;
 
            CASE
                WHEN v_avg_score >= 85 THEN v_label := 'Strong';
                WHEN v_avg_score >= 75 THEN v_label := 'Satisfactory';
                ELSE v_label := 'Needs Attention';
            END CASE;
 
            DBMS_OUTPUT.PUT_LINE('Min: ' || v_min_score || ' | Max: ' || v_max_score
                || ' | Avg: ' || ROUND(v_avg_score, 1));
            DBMS_OUTPUT.PUT_LINE('Label: ' || v_label);
 
            DBMS_OUTPUT.PUT_LINE('Below average:');
            FOR i IN 1..v_scores.COUNT LOOP
                IF v_scores(i).score IS NOT NULL AND v_scores(i).score < v_avg_score THEN
                    DBMS_OUTPUT.PUT_LINE(' - ' || v_scores(i).full_name || ' (' || v_scores(i).score || ')');
                    v_total_below_avg := v_total_below_avg + 1;
                END IF;
            END LOOP;
 
            IF v_avg_score > v_best_avg THEN
                v_best_avg := v_avg_score;
                v_best_course_name := v_course.course_name;
            END IF;
        END IF;
 
        v_courses_processed := v_courses_processed + 1;
        DBMS_OUTPUT.PUT_LINE(' ');
    END LOOP;
    CLOSE c_courses;
 
    DBMS_OUTPUT.PUT_LINE('===== SUMMARY =====');
    DBMS_OUTPUT.PUT_LINE('Courses Processed: ' || v_courses_processed);
    IF v_best_course_name IS NOT NULL THEN
        DBMS_OUTPUT.PUT_LINE('Highest Average Course: ' || v_best_course_name || ' (' || ROUND(v_best_avg, 1) || ')');
    END IF;
    DBMS_OUTPUT.PUT_LINE('Total Below-Average Students: ' || v_total_below_avg);
END;
/
 