-- ===========================================
-- Purpose : Testing for registration day
-- Author : MUGISHA INTWALI PRINCE | ID: 20253SEN036
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    v_message       VARCHAR2(400);

    v_enrollment_id NUMBER;

    v_old_gpa       NUMBER;
    v_new_gpa       NUMBER;

    v_log_count     NUMBER;

    v_changed       NUMBER;
    v_unchanged     NUMBER;

BEGIN
    DBMS_OUTPUT.PUT_LINE('====================================');
    DBMS_OUTPUT.PUT_LINE('     REGISTRATION DAY TEST');
    DBMS_OUTPUT.PUT_LINE('====================================');

    --------------------------------------------------
    -- STEP 1: TEST CONDITIONS
    --------------------------------------------------

    UPDATE STUDENTS
    SET STATUS = 'Suspended'
    WHERE STUDENT_ID = 1049;

    UPDATE COURSES
    SET MAX_STUDENTS = 3
    WHERE COURSE_ID = 115;

    DBMS_OUTPUT.PUT_LINE('STEP 1: Test conditions prepared.');

    --------------------------------------------------
    -- STEP 2: ENROLLMENT REQUESTS
    --------------------------------------------------

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'STEP 2: ENROLLMENT REQUESTS');

    FOR request_record IN (
        SELECT 1010 AS STUDENT_ID, 103 AS COURSE_ID FROM DUAL
        UNION ALL
        SELECT 1001, 101 FROM DUAL
        UNION ALL
        SELECT 1016, 110 FROM DUAL
        UNION ALL
        SELECT 1049, 104 FROM DUAL
        UNION ALL
        SELECT 1020, 115 FROM DUAL
        UNION ALL
        SELECT 9999, 101 FROM DUAL
        UNION ALL
        SELECT 1030, 999 FROM DUAL
    )
    LOOP

        pr_enroll_student(
            p_student_id => request_record.STUDENT_ID,
            p_course_id  => request_record.COURSE_ID,
            p_message    => v_message
        );

        DBMS_OUTPUT.PUT_LINE(
            'Student ' || request_record.STUDENT_ID ||
            ', Course ' || request_record.COURSE_ID ||
            ': ' || v_message
        );

    END LOOP;

    --------------------------------------------------
    -- STEP 3: RECORD SCORES
    --------------------------------------------------

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'STEP 3: RECORD SCORES');

    -- T8: Find enrollment ID dynamically
    SELECT ENROLLMENT_ID
    INTO v_enrollment_id
    FROM ENROLLMENTS
    WHERE STUDENT_ID = 1010
      AND COURSE_ID = 103
      AND STATUS = 'Active';

    pr_record_score(
        p_enrollment_id => v_enrollment_id,
        p_score         => 87.3,
        p_message       => v_message
    );

    DBMS_OUTPUT.PUT_LINE('T8: ' || v_message);

    -- T9: Score for enrollment 3
    pr_record_score(
        p_enrollment_id => 3,
        p_score         => 91.2,
        p_message       => v_message
    );

    DBMS_OUTPUT.PUT_LINE('T9: ' || v_message);

    -- T10: Invalid score for enrollment 5
    pr_record_score(
        p_enrollment_id => 5,
        p_score         => 105,
        p_message       => v_message
    );

    DBMS_OUTPUT.PUT_LINE('T10: ' || v_message);

    -- T11: Nonexistent enrollment
    pr_record_score(
        p_enrollment_id => 9999,
        p_score         => 80,
        p_message       => v_message
    );

    DBMS_OUTPUT.PUT_LINE('T11: ' || v_message);

    --------------------------------------------------
    -- STEP 4: RECALCULATE GPA
    --------------------------------------------------

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'STEP 4: GPA RECALCULATION');

    -- Student 1001
    pr_recalculate_gpa(
        p_student_id => 1001,
        p_old_gpa    => v_old_gpa,
        p_new_gpa    => v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'Student 1001: ' ||
        TO_CHAR(v_old_gpa, '0.00') ||
        ' -> ' ||
        TO_CHAR(v_new_gpa, '0.00')
    );

    -- Student 1010
    pr_recalculate_gpa(
        p_student_id => 1010,
        p_old_gpa    => v_old_gpa,
        p_new_gpa    => v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'Student 1010: ' ||
        TO_CHAR(v_old_gpa, '0.00') ||
        ' -> ' ||
        TO_CHAR(v_new_gpa, '0.00')
    );

    --------------------------------------------------
    -- STEP 5: COURSE REPORT
    --------------------------------------------------

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'STEP 5: COURSE REPORT');

    pr_course_report('Computer Science');

    --------------------------------------------------
    -- STEP 6: VERIFICATION
    --------------------------------------------------

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'STEP 6: LOG VERIFICATION');

    FOR log_record IN (
        SELECT ACTION, COUNT(*) AS TOTAL
        FROM REGISTRAR_LOG
        GROUP BY ACTION
        ORDER BY ACTION
    )
    LOOP
        DBMS_OUTPUT.PUT_LINE(
            log_record.ACTION || ': ' || log_record.TOTAL
        );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'DATABASE OBJECT STATUS');

    FOR object_record IN (
        SELECT OBJECT_NAME, OBJECT_TYPE, STATUS
        FROM USER_OBJECTS
        WHERE OBJECT_TYPE IN ('FUNCTION', 'PROCEDURE')
          AND (
              OBJECT_NAME LIKE 'FN\_%' ESCAPE '\'
              OR OBJECT_NAME LIKE 'PR\_%' ESCAPE '\'
          )
        ORDER BY OBJECT_TYPE, OBJECT_NAME
    )
    LOOP
        DBMS_OUTPUT.PUT_LINE(
            object_record.OBJECT_TYPE || ' - ' ||
            object_record.OBJECT_NAME || ' - ' ||
            object_record.STATUS
        );
    END LOOP;

    --------------------------------------------------
    -- STEP 7: CLEAN UP
    --------------------------------------------------

    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'STEP 7: ROLLBACK COMPLETED.');

END;
/