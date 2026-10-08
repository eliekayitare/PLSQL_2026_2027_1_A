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