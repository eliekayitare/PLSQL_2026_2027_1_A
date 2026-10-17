-- ===========================================
-- TASK A1: SQL recap
-- Student: mugisha Intwali prince | ID: 20253sen036
-- Student: mutware shammah        | ID: 20253sen015
-- ===========================================

SELECT 
    S.FIRST_NAME || ' ' || S.LAST_NAME AS FULL_NAME, 
    COUNT(E.COURSE_ID) AS TOTAL_COURSES, 
    ROUND(AVG(E.SCORE), 1) AS AVERAGE_SCORE, 
    MAX(E.SCORE) AS HIGHEST_SCORE, 
    RANK() OVER(ORDER BY AVG(E.SCORE) DESC) AS STUDENT_RANK 
FROM STUDENTS S
INNER JOIN ENROLLMENTS E ON S.STUDENT_ID = E.STUDENT_ID
WHERE E.SCORE IS NOT NULL
GROUP BY S.STUDENT_ID, S.FIRST_NAME, S.LAST_NAME
HAVING AVG(E.SCORE) >= 85;

-- ===========================================
-- TASK A2: PL/SQL Fundamentals
-- Student: mugisha Intwali prince | ID: 20253sen036
-- Student: mutware shammah        | ID: 20253sen015
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
    V_COURSE_CODE COURSES.COURSE_CODE%TYPE;
    V_CREDIT COURSES.CREDITS%TYPE;
    V_MAX_STUDENTS COURSES.MAX_STUDENTS%TYPE;
    V_NUM_ENROLLMENTS NUMBER;
    V_FILL_RATE NUMBER(5, 1);
    V_DEMAND VARCHAR2(100);
    V_COUNT_LOW NUMBER := 0;
    V_COUNT_MOD NUMBER := 0;
    V_COUNT_HIGH NUMBER := 0;

BEGIN
    FOR I IN 101 .. 115 LOOP
        
        SELECT C.COURSE_CODE, C.CREDITS, COUNT(E.STUDENT_ID), C.MAX_STUDENTS INTO V_COURSE_CODE, V_CREDIT, V_NUM_ENROLLMENTS, V_MAX_STUDENTS 
        FROM COURSES C 
        INNER JOIN ENROLLMENTS E ON C.COURSE_ID = E.COURSE_ID
        GROUP BY C.COURSE_ID, C.COURSE_CODE, C.CREDITS, C.MAX_STUDENTS
        HAVING C.COURSE_ID = I;
        
        V_FILL_RATE := (V_NUM_ENROLLMENTS/ V_MAX_STUDENTS) * 100;
        
        CASE
            WHEN V_FILL_RATE < 20 THEN V_DEMAND := 'Low Demand';
            WHEN V_FILL_RATE >= 20 AND V_FILL_RATE <= 50 THEN V_DEMAND := 'Moderate Demand';
            WHEN V_FILL_RATE > 50 THEN V_DEMAND := 'High Demand';
        END CASE;  


        IF v_demand = 'Low Demand' THEN
            v_count_low := v_count_low + 1;
        ELSIF v_demand = 'Moderate Demand' THEN
            v_count_mod := v_count_mod + 1;
        ELSE
            v_count_high := v_count_high + 1;
        END IF;
        
        DBMS_OUTPUT.PUT_LINE('Course Code: ' || ' '|| v_course_code);
        DBMS_OUTPUT.PUT_LINE('Course Credit: ' || ' '|| V_CREDIT);
        DBMS_OUTPUT.PUT_LINE('Number of enrolled students: ' || ' '|| v_num_enrollments);
        DBMS_OUTPUT.PUT_LINE('Fill rate: ' || ' '|| v_fill_rate || '%');
        DBMS_OUTPUT.PUT_LINE('Course Demand: ' || ' '|| v_demand);
        DBMS_OUTPUT.PUT_LINE('_________________________________');
        
    END LOOP;
END;
/

-- ===========================================
-- TASK B1: Implicit Cursors
-- Student: mugisha Intwali prince | ID: 20253sen036
-- Student: mutware shammah        | ID: 20253sen015
-- ===========================================

SET SERVEROUTPUT ON;

BEGIN
    UPDATE ENROLLMENTS
    SET STATUS = 'Completed'
    WHERE GRADE IS NOT NULL
      AND COURSE_ID IN (
          SELECT COURSE_ID
          FROM COURSES
          WHERE DEPARTMENT = 'Mathematics'
      );

    IF SQL%FOUND THEN
        DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT || ' enrollment(s) marked as Completed');
    ELSE
        DBMS_OUTPUT.PUT_LINE('No enrollments updated');
    END IF;

    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/

-- ===========================================
-- TASK B2: Implicit Cursors
-- Student: mugisha Intwali prince | ID: 20253sen036
-- Student: mutware shammah        | ID: 20253sen015
-- ===========================================

SET SERVEROUTPUT ON;

ACCEPT STID NUMBER PROMPT 'Enter student ID.';
ACCEPT CRSID NUMBER PROMPT 'Enter course ID';

DECLARE
V_STUDENT_ID NUMBER := &STID;
V_COURSE_ID NUMBER := &CRSID;

BEGIN
    DELETE FROM ENROLLMENTS 
    WHERE STUDENT_ID = V_STUDENT_ID AND COURSE_ID = V_COURSE_ID;
    
    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE( 'No enrollment found for student '|| V_STUDENT_ID ||  ' in  course '|| V_COURSE_ID);
    ELSE 
        DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT || 'Enrollment removed');
    END IF;
    ROLLBACK;    

EXCEPTION

    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('AN UNEXPECTED ERROR OCCURED!');
END;
/

--SECTION C
-- ===========================================
-- TASK C1:  Explicit Cursors and Cursor Attributes
-- Student: mugisha Intwali prince | ID: 20253sen036
-- Student: mutware shammah        | ID: 20253sen015
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
    CURSOR STUDENT_CURSOR IS
        SELECT STUDENT_ID, FIRST_NAME|| ' '||LAST_NAME AS FULL_NAME, EMAIL, GPA 
        FROM STUDENTS WHERE ENROLLMENT_DATE = DATE  '2024-09-01'
        ORDER BY GPA DESC;
    
    V_STUDENT STUDENT_CURSOR%ROWTYPE;   
    V_COUNTER NUMBER := 1;
    V_GPA_SUM NUMBER := 0;
    GPA_AVG NUMBER(3,1);

BEGIN
    OPEN STUDENT_CURSOR;
    LOOP
        FETCH STUDENT_CURSOR INTO V_STUDENT;
    
        DBMS_OUTPUT.PUT_LINE(
        V_COUNTER || '. [ ' || V_STUDENT.FULL_NAME || ' ] ' || ' [' || V_STUDENT.STUDENT_ID || '] ' || ' [' || V_STUDENT.EMAIL|| '] ' || 'GPA:' || '['|| V_STUDENT.GPA ||'] ');
        V_GPA_SUM := V_GPA_SUM + V_STUDENT.GPA;
        V_COUNTER := V_COUNTER + 1;
        
        EXIT WHEN STUDENT_CURSOR%NOTFOUND;
        
    END LOOP;  
    CLOSE STUDENT_CURSOR;
    GPA_AVG := V_GPA_SUM/ V_COUNTER;
    DBMS_OUTPUT.PUT_LINE('Cohort Average GPA: ' || GPA_AVG);

END;
/

-- ===========================================
-- TASK C2:  Explicit Cursors and Cursor Attributes
-- Student: mugisha Intwali prince | ID: 20253sen036
-- Student: mutware shammah        | ID: 20253sen015
-- ===========================================

SET SERVEROUTPUT ON


DECLARE
    CURSOR EMPLOYEE_CURSOR IS
        SELECT * FROM EMPLOYEES
        ORDER BY SALARY DESC;
    
    V_EMPLOYEES EMPLOYEE_CURSOR%ROWTYPE;    

BEGIN
    IF EMPLOYEE_CURSOR%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('CURSOR STATE : OPEN.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('CURSOR STATE: CLOSED.');
    END IF;    
    OPEN EMPLOYEE_CURSOR;
        IF EMPLOYEE_CURSOR%ISOPEN THEN
            DBMS_OUTPUT.PUT_LINE('CURSOR STATE : OPEN.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('CURSOR STATE: CLOSED.');
        END IF; 
        FOR I IN 1..5 LOOP
            FETCH EMPLOYEE_CURSOR INTO V_EMPLOYEES;
            DBMS_OUTPUT.PUT_LINE(EMPLOYEE_CURSOR%ROWCOUNT || '. ' || V_EMPLOYEES.FIRST_NAME ||' '|| V_EMPLOYEES.LAST_NAME);
        END LOOP; 
        DBMS_OUTPUT.PUT_LINE('AFFECTED ROWS: ' || EMPLOYEE_CURSOR%ROWCOUNT);   
    CLOSE EMPLOYEE_CURSOR;    
    
        
END;
/
--The %rowcount after the loop is not the number of employees in the table because the 
--%rowcount returns the number of affected rows only.


--SECTION D
-- ===========================================
-- TASK D1: Cursor FOR Loops and Cursors with Parameters
-- Student: mugisha Intwali prince | ID: 20253sen036
-- Student: mutware shammah        | ID: 20253sen015
-- ===========================================
SET SERVEROUTPUT ON;

DECLARE
    -- Cursor with one parameter
    CURSOR COURSE_ROSTER(p_course_id NUMBER) IS
        SELECT S.FIRST_NAME || ' ' || S.LAST_NAME AS FULL_NAME,
               E.SCORE,
               E.GRADE
        FROM STUDENTS S
        JOIN ENROLLMENTS E
            ON S.STUDENT_ID = E.STUDENT_ID
        WHERE E.COURSE_ID = p_course_id
        ORDER BY
            CASE WHEN E.SCORE IS NULL THEN 1 ELSE 0 END,
            E.SCORE DESC;

    v_course_name COURSES.COURSE_NAME%TYPE;

    v_total_students NUMBER;
    v_graded_students NUMBER;
    v_total_score NUMBER;
    v_average_score NUMBER;

BEGIN
    -- Process courses 101, 103 and 110
    FOR course_rec IN (
        SELECT COURSE_ID, COURSE_NAME
        FROM COURSES
        WHERE COURSE_ID IN (101, 103, 110)
        ORDER BY COURSE_ID
    )
    LOOP
        v_course_name := course_rec.COURSE_NAME;

        v_total_students := 0;
        v_graded_students := 0;
        v_total_score := 0;
        v_average_score := 0;

        DBMS_OUTPUT.PUT_LINE(CHR(10) || '================================');
        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || v_course_name ||
            ' (ID: ' || course_rec.COURSE_ID || ')'
        );
        DBMS_OUTPUT.PUT_LINE('================================');

        -- Process students in this course
        FOR student_rec IN COURSE_ROSTER(course_rec.COURSE_ID)
        LOOP
            v_total_students := v_total_students + 1;

            IF student_rec.SCORE IS NULL THEN
                DBMS_OUTPUT.PUT_LINE(
                    student_rec.FULL_NAME ||
                    ' | Score: Not graded | Grade: ' ||
                    NVL(student_rec.GRADE, 'N/A')
                );
            ELSE
                v_graded_students := v_graded_students + 1;
                v_total_score := v_total_score + student_rec.SCORE;

                DBMS_OUTPUT.PUT_LINE(
                    student_rec.FULL_NAME ||
                    ' | Score: ' || student_rec.SCORE ||
                    ' | Grade: ' || NVL(student_rec.GRADE, 'N/A')
                );
            END IF;
        END LOOP;

        IF v_total_students = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No students enrolled');
        ELSE
            IF v_graded_students > 0 THEN
                v_average_score :=
                    v_total_score / v_graded_students;
            END IF;

            DBMS_OUTPUT.PUT_LINE('--------------------------------');
            DBMS_OUTPUT.PUT_LINE(
                'Number of students: ' || v_total_students
            );
            DBMS_OUTPUT.PUT_LINE(
                'Number graded: ' || v_graded_students
            );

            IF v_graded_students > 0 THEN
                DBMS_OUTPUT.PUT_LINE(
                    'Average graded score: ' ||
                    TO_CHAR(ROUND(v_average_score, 2), 'FM999990.00')
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'Average graded score: N/A'
                );
            END IF;
        END IF;
    END LOOP;
END;
/


-- ===========================================
-- TASK D2: Cursor FOR Loops and Cursors with Parameters
-- Student: mugisha Intwali prince | ID: 20253sen036
-- Student: mutware shammah        | ID: 20253sen015
-- ===========================================
SET SERVEROUTPUT ON;

DECLARE
    
    CURSOR STAFF_CURSOR (
        p_department VARCHAR2,
        p_min_salary NUMBER
    ) IS
        SELECT FIRST_NAME, LAST_NAME, SALARY
        FROM EMPLOYEES
        WHERE DEPARTMENT = p_department
          AND SALARY > p_min_salary
        ORDER BY SALARY DESC;

    v_avg_salary       NUMBER;
    v_staff_count      NUMBER;
    v_listed_employees NUMBER := 0;

BEGIN
    -- Outer loop: process every department
    FOR dept_rec IN (
        SELECT DEPARTMENT_NAME
        FROM DEPARTMENTS
        ORDER BY DEPARTMENT_NAME
    )
    LOOP
        DBMS_OUTPUT.PUT_LINE(CHR(10) || '================================');
        DBMS_OUTPUT.PUT_LINE(
            'Department: ' || dept_rec.DEPARTMENT_NAME
        );
        DBMS_OUTPUT.PUT_LINE('================================');

        -- Count staff in this department
        SELECT COUNT(*)
        INTO v_staff_count
        FROM EMPLOYEES
        WHERE DEPARTMENT = dept_rec.DEPARTMENT_NAME;

        IF v_staff_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No staff in this department');

        ELSE
            -- Calculate the department's average salary
            SELECT AVG(SALARY)
            INTO v_avg_salary
            FROM EMPLOYEES
            WHERE DEPARTMENT = dept_rec.DEPARTMENT_NAME;

            DBMS_OUTPUT.PUT_LINE(
                'Department Average Salary: RWF ' ||
                TO_CHAR(ROUND(v_avg_salary, 2), 'FM999,999,990.00')
            );

            -- Inner loop: list employees earning above average
            FOR emp_rec IN STAFF_CURSOR(
                dept_rec.DEPARTMENT_NAME,
                v_avg_salary
            )
            LOOP
                DBMS_OUTPUT.PUT_LINE(
                    emp_rec.FIRST_NAME || ' ' ||
                    emp_rec.LAST_NAME ||
                    ' | Salary: RWF ' ||
                    TO_CHAR(emp_rec.SALARY, 'FM999,999,999') ||
                    ' | Above Average: RWF ' ||
                    TO_CHAR(
                        ROUND(emp_rec.SALARY - v_avg_salary, 2),
                        'FM999,999,990.00'
                    )
                );

                v_listed_employees := v_listed_employees + 1;
            END LOOP;
        END IF;
    END LOOP;

    -- Final total
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '================================');
    DBMS_OUTPUT.PUT_LINE(
        'Total employees listed: ' || v_listed_employees
    );
    DBMS_OUTPUT.PUT_LINE('================================');

END;
/


--Section E 
-- ===========================================
-- TASK E1: Cursor Variables
-- Student: mugisha Intwali prince | ID: 20253sen036
-- Student: mutware shammah        | ID: 20253sen015
-- ===========================================
SET SERVEROUTPUT ON;

DECLARE
    
    v_report VARCHAR2(20) := 'HONOURS';

   
    v_cursor SYS_REFCURSOR;

   
    v_student_id     STUDENTS.STUDENT_ID%TYPE;
    v_full_name      VARCHAR2(200);
    v_gpa            STUDENTS.GPA%TYPE;
    v_enrollment_date STUDENTS.ENROLLMENT_DATE%TYPE;

BEGIN
    
    IF v_report = 'HONOURS' THEN

        OPEN v_cursor FOR
            SELECT STUDENT_ID,
                   FIRST_NAME || ' ' || LAST_NAME AS FULL_NAME,
                   GPA,
                   ENROLLMENT_DATE
            FROM STUDENTS
            WHERE GPA >= 3.7
            ORDER BY GPA DESC;

    ELSIF v_report = 'PROBATION' THEN

        OPEN v_cursor FOR
            SELECT STUDENT_ID,
                   FIRST_NAME || ' ' || LAST_NAME AS FULL_NAME,
                   GPA,
                   ENROLLMENT_DATE
            FROM STUDENTS
            WHERE GPA < 3.0
            ORDER BY GPA ASC;

    ELSIF v_report = 'NEW_INTAKE' THEN

        OPEN v_cursor FOR
            SELECT STUDENT_ID,
                   FIRST_NAME || ' ' || LAST_NAME AS FULL_NAME,
                   GPA,
                   ENROLLMENT_DATE
            FROM STUDENTS
            WHERE ENROLLMENT_DATE >= DATE '2024-09-01'
            ORDER BY ENROLLMENT_DATE DESC;

    ELSE
        DBMS_OUTPUT.PUT_LINE('Unknown report type');
    END IF;

       IF v_report IN ('HONOURS', 'PROBATION', 'NEW_INTAKE') THEN

        DBMS_OUTPUT.PUT_LINE('Report: ' || v_report);
        DBMS_OUTPUT.PUT_LINE('------------------------------------------');

        LOOP
            FETCH v_cursor
            INTO v_student_id,
                 v_full_name,
                 v_gpa,
                 v_enrollment_date;

            EXIT WHEN v_cursor%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE(
                'ID: ' || v_student_id ||
                ' | Name: ' || v_full_name ||
                ' | GPA: ' || v_gpa ||
                ' | Enrolled: ' ||
                TO_CHAR(v_enrollment_date, 'DD-MON-YYYY')
            );
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('------------------------------------------');
        DBMS_OUTPUT.PUT_LINE(
            'Total rows: ' || v_cursor%ROWCOUNT
        );

        CLOSE v_cursor;

    END IF;

END;
/


--Section F
-- ===========================================
-- TASK F: FOR UPDATE and WHERE CURRENT OF
-- Student: mugisha Intwali prince | ID: 20253sen036
-- Student: mutware shammah        | ID: 20253sen015
-- ===========================================
SET SERVEROUTPUT ON;

DECLARE
    CURSOR CUR_COURSE_101 IS
        SELECT STUDENT_ID, SCORE, GRADE
        FROM ENROLLMENTS
        WHERE COURSE_ID = 101
          AND SCORE IS NOT NULL
          AND SCORE < 80
        FOR UPDATE OF SCORE, GRADE;

    V_NEW_SCORE ENROLLMENTS.SCORE%TYPE;
    V_NEW_GRADE ENROLLMENTS.GRADE%TYPE;
    V_COUNT NUMBER := 0;

BEGIN
    FOR REC IN CUR_COURSE_101 LOOP
        
        V_NEW_SCORE := LEAST(REC.SCORE + 3, 100);
        
        V_NEW_GRADE :=
            CASE
                WHEN V_NEW_SCORE >= 90 THEN 'A'
                WHEN V_NEW_SCORE >= 80 THEN 'B'
                WHEN V_NEW_SCORE >= 70 THEN 'C'
                WHEN V_NEW_SCORE >= 60 THEN 'D'
                ELSE 'F'
            END;

        UPDATE ENROLLMENTS
        SET SCORE = V_NEW_SCORE,
            GRADE = V_NEW_GRADE
        WHERE CURRENT OF CUR_COURSE_101;

        DBMS_OUTPUT.PUT_LINE(
            'Student ' || REC.STUDENT_ID || ': ' ||
            REC.SCORE || ' (' || REC.GRADE || ') -> ' ||
            V_NEW_SCORE || ' (' || V_NEW_GRADE || ')'
        );

        V_COUNT := V_COUNT + 1;

    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Total enrollments curved: ' || V_COUNT);

    -- FOR UPDATE locks the selected rows against conflicting updates
    -- by other transactions while this transaction holds the locks.
    -- The locks are released by COMMIT or ROLLBACK, or when the
    -- session ends and the transaction is terminated.

    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('Changes rolled back.');

END;
/


--SECTION G
-- ===========================================
-- TASK G1: Combined Challenge
-- Student: mugisha Intwali prince | ID: 20253sen036
-- Student: mutware shammah        | ID: 20253sen015
-- ===========================================
SET SERVEROUTPUT ON;

DECLARE
    -- Explicit outer cursor: Computer Science courses
    CURSOR C_COURSES IS
        SELECT COURSE_ID,
               COURSE_CODE,
               COURSE_NAME,
               INSTRUCTOR,
               MAX_STUDENTS
        FROM COURSES
        WHERE DEPARTMENT = 'Computer Science'
        ORDER BY COURSE_CODE;

    -- Parameterized inner cursor: enrollments for one course
    CURSOR C_ENROLLMENTS (p_course_id COURSES.COURSE_ID%TYPE) IS
        SELECT E.STUDENT_ID,
               S.FIRST_NAME || ' ' || S.LAST_NAME AS FULL_NAME,
               E.SCORE
        FROM ENROLLMENTS E
        JOIN STUDENTS S
          ON S.STUDENT_ID = E.STUDENT_ID
        WHERE E.COURSE_ID = p_course_id;

    -- Variables for the outer cursor
    V_COURSE_ID    COURSES.COURSE_ID%TYPE;
    V_COURSE_CODE  COURSES.COURSE_CODE%TYPE;
    V_COURSE_NAME  COURSES.COURSE_NAME%TYPE;
    V_INSTRUCTOR   COURSES.INSTRUCTOR%TYPE;
    V_MAX_STUDENTS COURSES.MAX_STUDENTS%TYPE;

    -- Variables for course statistics
    V_ENROLLED_COUNT NUMBER;
    V_GRADED_COUNT   NUMBER;
    V_SCORE_SUM      NUMBER;
    V_MIN_SCORE      NUMBER;
    V_MAX_SCORE      NUMBER;
    V_AVG_SCORE      NUMBER;
    V_PERFORMANCE    VARCHAR2(30);
    V_BELOW_COUNT    NUMBER;

    -- Overall report summary
    V_COURSES_PROCESSED NUMBER := 0;
    V_TOTAL_BELOW       NUMBER := 0;
    V_HIGHEST_AVG       NUMBER := NULL;
    V_TOP_COURSE_CODE   COURSES.COURSE_CODE%TYPE;
    V_TOP_COURSE_NAME   COURSES.COURSE_NAME%TYPE;

BEGIN
    DBMS_OUTPUT.PUT_LINE('COMPUTER SCIENCE COURSE PERFORMANCE REPORT');
    DBMS_OUTPUT.PUT_LINE('=========================================');

    -- Explicit outer cursor: OPEN, FETCH, CLOSE
    OPEN C_COURSES;

    LOOP
        FETCH C_COURSES
        INTO V_COURSE_ID,
             V_COURSE_CODE,
             V_COURSE_NAME,
             V_INSTRUCTOR,
             V_MAX_STUDENTS;

        EXIT WHEN C_COURSES%NOTFOUND;

        V_COURSES_PROCESSED := V_COURSES_PROCESSED + 1;

        -- Reset statistics for the current course
        V_ENROLLED_COUNT := 0;
        V_GRADED_COUNT := 0;
        V_SCORE_SUM := 0;
        V_MIN_SCORE := NULL;
        V_MAX_SCORE := NULL;
        V_AVG_SCORE := NULL;
        V_BELOW_COUNT := 0;

        DBMS_OUTPUT.PUT_LINE(CHR(10) || '-----------------------------------------');
        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || V_COURSE_CODE || ' - ' || V_COURSE_NAME
        );
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || V_INSTRUCTOR);

        -- First inner cursor loop: calculate statistics manually
        FOR ENR_REC IN C_ENROLLMENTS(V_COURSE_ID)
        LOOP
            V_ENROLLED_COUNT := V_ENROLLED_COUNT + 1;

            IF ENR_REC.SCORE IS NOT NULL THEN
                V_GRADED_COUNT := V_GRADED_COUNT + 1;
                V_SCORE_SUM := V_SCORE_SUM + ENR_REC.SCORE;

                IF V_MIN_SCORE IS NULL
                   OR ENR_REC.SCORE < V_MIN_SCORE THEN
                    V_MIN_SCORE := ENR_REC.SCORE;
                END IF;

                IF V_MAX_SCORE IS NULL
                   OR ENR_REC.SCORE > V_MAX_SCORE THEN
                    V_MAX_SCORE := ENR_REC.SCORE;
                END IF;
            END IF;
        END LOOP;

        -- Calculate average only when at least one score is graded
        IF V_GRADED_COUNT > 0 THEN
            V_AVG_SCORE := V_SCORE_SUM / V_GRADED_COUNT;

            -- Keep track of the course with the highest average
            IF V_HIGHEST_AVG IS NULL
               OR V_AVG_SCORE > V_HIGHEST_AVG THEN
                V_HIGHEST_AVG := V_AVG_SCORE;
                V_TOP_COURSE_CODE := V_COURSE_CODE;
                V_TOP_COURSE_NAME := V_COURSE_NAME;
            END IF;
        END IF;

        -- Classify the course using CASE
        V_PERFORMANCE :=
            CASE
                WHEN V_GRADED_COUNT = 0 THEN 'No results yet'
                WHEN V_AVG_SCORE >= 85 THEN 'Strong'
                WHEN V_AVG_SCORE >= 75 THEN 'Satisfactory'
                ELSE 'Needs Attention'
            END;

        DBMS_OUTPUT.PUT_LINE(
            'Enrollment: ' || V_ENROLLED_COUNT ||
            ' / ' || NVL(TO_CHAR(V_MAX_STUDENTS), 'N/A')
        );

        DBMS_OUTPUT.PUT_LINE('Number graded: ' || V_GRADED_COUNT);

        IF V_GRADED_COUNT > 0 THEN
            DBMS_OUTPUT.PUT_LINE(
                'Minimum score: ' || TO_CHAR(V_MIN_SCORE, 'FM990.00')
            );

            DBMS_OUTPUT.PUT_LINE(
                'Maximum score: ' || TO_CHAR(V_MAX_SCORE, 'FM990.00')
            );

            DBMS_OUTPUT.PUT_LINE(
                'Average score: ' || TO_CHAR(V_AVG_SCORE, 'FM990.00')
            );
        ELSE
            DBMS_OUTPUT.PUT_LINE('Minimum score: N/A');
            DBMS_OUTPUT.PUT_LINE('Maximum score: N/A');
            DBMS_OUTPUT.PUT_LINE('Average score: N/A');
        END IF;

        DBMS_OUTPUT.PUT_LINE('Performance: ' || V_PERFORMANCE);
        DBMS_OUTPUT.PUT_LINE('Students below course average:');

        IF V_GRADED_COUNT > 0 THEN
            -- Second pass: the average is now known, so list students
            FOR ENR_REC IN C_ENROLLMENTS(V_COURSE_ID)
            LOOP
                IF ENR_REC.SCORE IS NOT NULL
                   AND ENR_REC.SCORE < V_AVG_SCORE THEN

                    DBMS_OUTPUT.PUT_LINE(
                        '  - ' || ENR_REC.FULL_NAME ||
                        ' (Score: ' ||
                        TO_CHAR(ENR_REC.SCORE, 'FM990.00') || ')'
                    );

                    V_BELOW_COUNT := V_BELOW_COUNT + 1;
                    V_TOTAL_BELOW := V_TOTAL_BELOW + 1;
                END IF;
            END LOOP;
        END IF;

        IF V_BELOW_COUNT = 0 THEN
            DBMS_OUTPUT.PUT_LINE('  None');
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'Below-average student count: ' || V_BELOW_COUNT
        );

    END LOOP;

    CLOSE C_COURSES;

    -- Final summary
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=========================================');
    DBMS_OUTPUT.PUT_LINE('OVERALL SUMMARY');
    DBMS_OUTPUT.PUT_LINE('=========================================');

    DBMS_OUTPUT.PUT_LINE(
        'Courses processed: ' || V_COURSES_PROCESSED
    );

    IF V_TOP_COURSE_CODE IS NOT NULL THEN
        DBMS_OUTPUT.PUT_LINE(
            'Highest average course: ' ||
            V_TOP_COURSE_CODE || ' - ' || V_TOP_COURSE_NAME
        );

        DBMS_OUTPUT.PUT_LINE(
            'Highest average score: ' ||
            TO_CHAR(V_HIGHEST_AVG, 'FM990.00')
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Highest average course: No graded results');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Total below-average students found: ' || V_TOTAL_BELOW
    );

    DBMS_OUTPUT.PUT_LINE('=========================================');

END;
/
