-- ============================================================
-- ASSIGNMENT 4: AUCA REGISTRAR MODULE
-- PHASE 4: REGISTRATION DAY INTEGRATION TEST
-- Schema: ALAA
-- Author: [Alaa Balhusn] | ID: [28530]
-- ============================================================

-- ============================================
-- PHASE 4: REGISTRATION DAY INTEGRATION TEST
-- Author: Alaa Balhusn
-- ============================================

SET SERVEROUTPUT ON;
-- STEP 1: TEST CONDITIONS
BEGIN
    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1049;

    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('STEP 1: Test conditions completed.');
END;
/

-- ============================================
-- STEP 2: ENROLLMENT REQUESTS
-- ============================================

DECLARE
    v_message VARCHAR2(4000);
BEGIN
    FOR req IN (
        SELECT 1 AS request_no, 1010 AS student_id, 103 AS course_id FROM dual
        UNION ALL
        SELECT 2, 1001, 101 FROM dual
        UNION ALL
        SELECT 3, 1016, 110 FROM dual
        UNION ALL
        SELECT 4, 1049, 104 FROM dual
        UNION ALL
        SELECT 5, 1020, 115 FROM dual
        UNION ALL
        SELECT 6, 9999, 101 FROM dual
        UNION ALL
        SELECT 7, 1030, 999 FROM dual
        ORDER BY 1
    )
    LOOP
        pr_enroll_student(
            req.student_id,
            req.course_id,
            v_message
        );

        DBMS_OUTPUT.PUT_LINE(
            'Student ' || req.student_id ||
            ', Course ' || req.course_id ||
            ': ' || v_message
        );
    END LOOP;
END;
/

-- ============================================
-- STEP 3: RECORD SCORES
-- ============================================

DECLARE
    v_enrollment_id enrollments.enrollment_id%TYPE;
    v_message VARCHAR2(4000);
BEGIN

    -- Score 87.3 for student 1010 in course 103
    SELECT enrollment_id
    INTO v_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103;

    pr_record_score(v_enrollment_id, 87.3, v_message);

    DBMS_OUTPUT.PUT_LINE('Student 1010, Course 103: ' || v_message);


    -- Score 91.2 for enrollment 3
    pr_record_score(3, 91.2, v_message);

    DBMS_OUTPUT.PUT_LINE('Enrollment 3: ' || v_message);


    -- Score 105 for enrollment 5
    pr_record_score(5, 105, v_message);

    DBMS_OUTPUT.PUT_LINE('Enrollment 5: ' || v_message);


    -- Score 80 for enrollment 9999
    pr_record_score(9999, 80, v_message);

    DBMS_OUTPUT.PUT_LINE('Enrollment 9999: ' || v_message);

END;
/

-- ============================================
-- STEP 4: RECALCULATE GPA
-- ============================================

DECLARE
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
BEGIN

    -- Student 1001
    pr_recalculate_gpa(
        1001,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'Student 1001 GPA: ' ||
        TO_CHAR(v_old_gpa, 'FM990.00') ||
        ' -> ' ||
        TO_CHAR(v_new_gpa, 'FM990.00')
    );


    -- Student 1010
    pr_recalculate_gpa(
        1010,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'Student 1010 GPA: ' ||
        TO_CHAR(v_old_gpa, 'FM990.00') ||
        ' -> ' ||
        TO_CHAR(v_new_gpa, 'FM990.00')
    );

END;
/

-- ============================================
-- STEP 5: COURSE REPORT
-- ============================================

BEGIN
    DBMS_OUTPUT.PUT_LINE('STEP 5: COMPUTER SCIENCE REPORT');

    pr_course_report('Computer Science');
END;
/

-- ============================================
-- STEP 6: VERIFICATION
-- ============================================

-- Number of rows per action
SELECT
    action,
    COUNT(*) AS total_rows
FROM registrar_log
GROUP BY action
ORDER BY action;


-- Check validity of functions and procedures
SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
  AND (object_name LIKE 'FN_%' OR object_name LIKE 'PR_%')
ORDER BY object_type, object_name;


-- ============================================
-- STEP 7: CLEAN UP
-- ============================================

ROLLBACK;


-- Verify enrollments returned to 75
SELECT COUNT(*) AS total_enrollments
FROM enrollments;


-- Verify registrar log is empty
SELECT COUNT(*) AS total_log_rows
FROM registrar_log;

SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;
-- ============================================================
-- END OF PHASE 4
-- ============================================================