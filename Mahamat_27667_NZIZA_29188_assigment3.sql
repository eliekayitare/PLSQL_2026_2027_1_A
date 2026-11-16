-- =====================================================================
-- Students:
--   1. Mahamat Adam Hassan - Student ID: 27667
--   2. NZIZA IAN           - Student ID: 29188
-- =====================================================================
-- INSY 8311 - Database Development with PL/SQL (AUCA)
-- Chapter 3: Cursors and Advanced Data Processing - Practice Exercises 1-10
-- Tables: STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, DEPARTMENTS (lab setup script)
-- Run each block separately in SQL Developer (select the block, press F5).
-- =====================================================================
SET SERVEROUTPUT ON;

-- ---------------------------------------------------------------------
-- 1. Basic explicit cursor (OPEN - FETCH - CLOSE)
--    Courses of the Computer Science department with code and credits
-- ---------------------------------------------------------------------
DECLARE
    CURSOR c_cs_courses IS
        SELECT course_code, course_name, credits
        FROM   courses
        WHERE  department = 'Computer Science'
        ORDER  BY course_code;

    v_code    courses.course_code%TYPE;
    v_name    courses.course_name%TYPE;
    v_credits courses.credits%TYPE;
BEGIN
    OPEN c_cs_courses;
    DBMS_OUTPUT.PUT_LINE('--- Computer Science courses ---');
    LOOP
        FETCH c_cs_courses INTO v_code, v_name, v_credits;
        EXIT WHEN c_cs_courses%NOTFOUND;
        DBMS_OUTPUT.PUT_LINE(v_code || ' | ' || v_name || ' | Credits: ' || v_credits);
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('Total courses: ' || c_cs_courses%ROWCOUNT);
    CLOSE c_cs_courses;
END;
/

-- ---------------------------------------------------------------------
-- 2. Cursor attributes (implicit cursor SQL%ROWCOUNT)
--    Set status of all enrollments in course 110 to 'Completed'
-- ---------------------------------------------------------------------
BEGIN
    UPDATE enrollments
    SET    status = 'Completed'
    WHERE  course_id = 110;

    IF SQL%FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Enrollments updated: ' || SQL%ROWCOUNT);
    ELSE
        DBMS_OUTPUT.PUT_LINE('No enrollments found for course 110.');
    END IF;

    COMMIT;
END;
/

-- ---------------------------------------------------------------------
-- 3. %ROWTYPE: students with GPA below 3.0
-- ---------------------------------------------------------------------
DECLARE
    CURSOR c_low_gpa IS
        SELECT *
        FROM   students
        WHERE  gpa < 3.0
        ORDER  BY gpa;

    v_stu c_low_gpa%ROWTYPE;
BEGIN
    OPEN c_low_gpa;
    LOOP
        FETCH c_low_gpa INTO v_stu;
        EXIT WHEN c_low_gpa%NOTFOUND;
        DBMS_OUTPUT.PUT_LINE('ID: ' || v_stu.student_id ||
                             ' | ' || v_stu.first_name || ' ' || v_stu.last_name ||
                             ' | Email: ' || v_stu.email ||
                             ' | Phone: ' || v_stu.phone ||
                             ' | DOB: ' || TO_CHAR(v_stu.date_of_birth, 'YYYY-MM-DD') ||
                             ' | Enrolled: ' || TO_CHAR(v_stu.enrollment_date, 'YYYY-MM-DD') ||
                             ' | GPA: ' || v_stu.gpa ||
                             ' | Status: ' || v_stu.status);
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('Students below 3.0: ' || c_low_gpa%ROWCOUNT);
    CLOSE c_low_gpa;
END;
/

-- ---------------------------------------------------------------------
-- 4. Cursor with a parameter: courses and scores of one student
--    Used for students 1001, 1002 and 1003
-- ---------------------------------------------------------------------
DECLARE
    CURSOR c_student_courses (p_student_id NUMBER) IS
        SELECT c.course_name, e.score
        FROM   enrollments e
        JOIN   courses c ON c.course_id = e.course_id
        WHERE  e.student_id = p_student_id
        ORDER  BY c.course_name;

    v_course_name courses.course_name%TYPE;
    v_score       enrollments.score%TYPE;
BEGIN
    FOR v_id IN 1001 .. 1003 LOOP
        DBMS_OUTPUT.PUT_LINE('=== Student ' || v_id || ' ===');
        OPEN c_student_courses(v_id);
        LOOP
            FETCH c_student_courses INTO v_course_name, v_score;
            EXIT WHEN c_student_courses%NOTFOUND;
            DBMS_OUTPUT.PUT_LINE('  ' || v_course_name || ' : ' ||
                                 NVL(TO_CHAR(v_score), 'Not graded'));
        END LOOP;
        IF c_student_courses%ROWCOUNT = 0 THEN
            DBMS_OUTPUT.PUT_LINE('  (no enrollments)');
        END IF;
        CLOSE c_student_courses;
    END LOOP;
END;
/

-- ---------------------------------------------------------------------
-- 5. Multiple parameters: minimum and maximum score
-- ---------------------------------------------------------------------
DECLARE
    CURSOR c_score_range (p_min NUMBER, p_max NUMBER) IS
        SELECT s.first_name || ' ' || s.last_name AS student_name,
               c.course_name,
               e.score
        FROM   enrollments e
        JOIN   students    s ON s.student_id = e.student_id
        JOIN   courses     c ON c.course_id  = e.course_id
        WHERE  e.score BETWEEN p_min AND p_max
        ORDER  BY e.score DESC;
BEGIN
    DBMS_OUTPUT.PUT_LINE('--- Enrollments with score between 70 and 85 ---');
    FOR r IN c_score_range(70, 85) LOOP
        DBMS_OUTPUT.PUT_LINE(r.student_name || ' | ' || r.course_name || ' | ' || r.score);
    END LOOP;
END;
/

-- ---------------------------------------------------------------------
-- 6. REF CURSOR: choice 1 = students enrolled on 2023-09-01
--                choice 2 = students with GPA >= 3.8
--    Change v_choice to test both queries.
-- ---------------------------------------------------------------------
DECLARE
    v_choice NUMBER := 1;               -- 1 or 2
    v_cursor SYS_REFCURSOR;
    v_id     students.student_id%TYPE;
    v_fname  students.first_name%TYPE;
    v_lname  students.last_name%TYPE;
    v_gpa    students.gpa%TYPE;
    v_enroll students.enrollment_date%TYPE;
BEGIN
    IF v_choice = 1 THEN
        OPEN v_cursor FOR
            SELECT student_id, first_name, last_name, gpa, enrollment_date
            FROM   students
            WHERE  TRUNC(enrollment_date) = DATE '2023-09-01';
        DBMS_OUTPUT.PUT_LINE('--- Students enrolled on 2023-09-01 ---');
    ELSIF v_choice = 2 THEN
        OPEN v_cursor FOR
            SELECT student_id, first_name, last_name, gpa, enrollment_date
            FROM   students
            WHERE  gpa >= 3.8;
        DBMS_OUTPUT.PUT_LINE('--- Students with GPA >= 3.8 ---');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Invalid choice: use 1 or 2.');
        RETURN;
    END IF;

    LOOP
        FETCH v_cursor INTO v_id, v_fname, v_lname, v_gpa, v_enroll;
        EXIT WHEN v_cursor%NOTFOUND;
        DBMS_OUTPUT.PUT_LINE(v_id || ' | ' || v_fname || ' ' || v_lname ||
                             ' | GPA: ' || v_gpa ||
                             ' | Enrolled: ' || TO_CHAR(v_enroll, 'YYYY-MM-DD'));
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('Rows returned: ' || v_cursor%ROWCOUNT);
    CLOSE v_cursor;
END;
/

-- ---------------------------------------------------------------------
-- 7. Nested cursors: each course with its enrolled students
--    Outer cursor = courses, inner cursor (with parameter) = students
-- ---------------------------------------------------------------------
DECLARE
    CURSOR c_courses IS
        SELECT course_id, course_name
        FROM   courses
        ORDER  BY course_id;

    CURSOR c_students (p_course_id NUMBER) IS
        SELECT s.first_name || ' ' || s.last_name AS student_name,
               e.score
        FROM   enrollments e
        JOIN   students    s ON s.student_id = e.student_id
        WHERE  e.course_id = p_course_id
        ORDER  BY s.last_name;

    v_count NUMBER;
BEGIN
    FOR crs IN c_courses LOOP
        DBMS_OUTPUT.PUT_LINE('Course ' || crs.course_id || ': ' || crs.course_name);
        v_count := 0;
        FOR stu IN c_students(crs.course_id) LOOP
            v_count := v_count + 1;
            DBMS_OUTPUT.PUT_LINE('    - ' || stu.student_name ||
                                 ' (score: ' || NVL(TO_CHAR(stu.score), 'Not graded') || ')');
        END LOOP;
        IF v_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('    (no students enrolled)');
        END IF;
    END LOOP;
END;
/

-- ---------------------------------------------------------------------
-- 8. Cursor FOR UPDATE: 12% raise for the Psychology department
--    Uses FOR UPDATE OF salary and WHERE CURRENT OF
-- ---------------------------------------------------------------------
DECLARE
    CURSOR c_psych IS
        SELECT employee_id, first_name, last_name, salary
        FROM   employees
        WHERE  department = 'Psychology'
        FOR UPDATE OF salary;

    v_old_salary employees.salary%TYPE;
    v_new_salary employees.salary%TYPE;
BEGIN
    FOR emp IN c_psych LOOP
        v_old_salary := emp.salary;
        v_new_salary := ROUND(emp.salary * 1.12, 2);

        UPDATE employees
        SET    salary = v_new_salary
        WHERE  CURRENT OF c_psych;

        DBMS_OUTPUT.PUT_LINE(emp.first_name || ' ' || emp.last_name ||
                             ' | Before: ' || v_old_salary ||
                             ' | After: '  || v_new_salary);
    END LOOP;
    COMMIT;
END;
/

-- ---------------------------------------------------------------------
-- 9. Cursor with JOIN: employees earning over $75,000
--    EMPLOYEES.department is joined to DEPARTMENTS.department_name
-- ---------------------------------------------------------------------
DECLARE
    CURSOR c_high_earners IS
        SELECT e.first_name || ' ' || e.last_name AS emp_name,
               e.job_title,
               d.location,
               e.salary
        FROM   employees   e
        JOIN   departments d ON d.department_name = e.department
        WHERE  e.salary > 75000
        ORDER  BY e.salary DESC;
BEGIN
    FOR r IN c_high_earners LOOP
        DBMS_OUTPUT.PUT_LINE(r.emp_name || ' | ' || r.job_title ||
                             ' | ' || r.location ||
                             ' | $' || TO_CHAR(r.salary, 'FM999,999,990.00'));
    END LOOP;
END;
/

-- ---------------------------------------------------------------------
-- 10. Complete application: course performance report
--     Cursor with a course parameter, MIN / MAX / AVG score per course,
--     list of students, and students scoring below the course average
-- ---------------------------------------------------------------------
DECLARE
    CURSOR c_courses IS
        SELECT course_id, course_name
        FROM   courses
        ORDER  BY course_id;

    CURSOR c_course_students (p_course_id NUMBER) IS
        SELECT s.student_id,
               s.first_name || ' ' || s.last_name AS student_name,
               e.score
        FROM   enrollments e
        JOIN   students    s ON s.student_id = e.student_id
        WHERE  e.course_id = p_course_id
        ORDER  BY e.score DESC NULLS LAST;

    v_min    NUMBER;
    v_max    NUMBER;
    v_avg    NUMBER;
    v_total  NUMBER;
    v_below  NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('========== COURSE PERFORMANCE REPORT ==========');

    FOR crs IN c_courses LOOP
        -- Statistics for this course (NULL scores are ignored by MIN/MAX/AVG)
        SELECT MIN(score), MAX(score), ROUND(AVG(score), 2), COUNT(*)
        INTO   v_min, v_max, v_avg, v_total
        FROM   enrollments
        WHERE  course_id = crs.course_id;

        DBMS_OUTPUT.PUT_LINE(CHR(10) || 'Course ' || crs.course_id || ' - ' || crs.course_name);

        IF v_total = 0 THEN
            DBMS_OUTPUT.PUT_LINE('  No students enrolled.');
        ELSIF v_avg IS NULL THEN
            DBMS_OUTPUT.PUT_LINE('  ' || v_total || ' student(s) enrolled, no scores recorded yet.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('  Enrolled: ' || v_total ||
                                 ' | Min: ' || v_min ||
                                 ' | Max: ' || v_max ||
                                 ' | Average: ' || v_avg);
            v_below := 0;

            FOR stu IN c_course_students(crs.course_id) LOOP
                IF stu.score IS NULL THEN
                    DBMS_OUTPUT.PUT_LINE('    ' || stu.student_name || ' : Not graded');
                ELSIF stu.score < v_avg THEN
                    v_below := v_below + 1;
                    DBMS_OUTPUT.PUT_LINE('    ' || stu.student_name || ' : ' || stu.score ||
                                         '  <-- below average');
                ELSE
                    DBMS_OUTPUT.PUT_LINE('    ' || stu.student_name || ' : ' || stu.score);
                END IF;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE('  Students below average: ' || v_below);
        END IF;
    END LOOP;
END;
/
