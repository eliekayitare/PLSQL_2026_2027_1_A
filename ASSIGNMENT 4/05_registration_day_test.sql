NAME:INEZA Hope
 ID: 20252SEN107

Rules tested:
R1 - Only Active students may enroll
R2 - No duplicate course enrollment
R3 - Course capacity
R4 - 500-level course requires GPA >= 3.0
R5 - Scores 0-100 and rounded to nearest 0.5
R6 - Letter grade calculation
R7 - GPA recalculation
R8 - Registrar logging
R9 - No COMMIT/ROLLBACK inside procedures


PHASE 4 - STEP 1: Prepare registration-day test data

BEGIN
    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1004;

    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('Test data prepared.');
END;
/

 STEP 2: Process registration requests

DECLARE
    v_message VARCHAR2(200);

    CURSOR c_requests IS
        SELECT 1010 AS student_id, 103 AS course_id FROM dual
        UNION ALL
        SELECT 1001, 101 FROM dual
        UNION ALL
        SELECT 1016, 110 FROM dual
        UNION ALL
        SELECT 1004, 104 FROM dual
        UNION ALL
        SELECT 1020, 115 FROM dual
        UNION ALL
        SELECT 9999, 101 FROM dual
        UNION ALL
        SELECT 1030, 999 FROM dual;
BEGIN
    FOR rec IN c_requests
    LOOP
        pr_enroll_student(
            rec.student_id,
            rec.course_id,
            v_message
        );

        DBMS_OUTPUT.PUT_LINE(
            'Student ' || rec.student_id ||
            ' / Course ' || rec.course_id ||
            ': ' || v_message
        );
    END LOOP;
END;
/


STEP 3: Record scores


DECLARE
    v_message       VARCHAR2(200);
    v_new_enrollment_id enrollments.enrollment_id%TYPE;
BEGIN

    SELECT MAX(enrollment_id)
    INTO v_new_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103;

    pr_record_score(
        v_new_enrollment_id,
        87.3,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE(
        'Score test - 1010/103: ' || v_message
    );

        pr_record_score(
        3,
        91.2,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE(
        'Score test - Enrollment 3: ' || v_message
    );


    pr_record_score(
        5,
        105,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE(
        'Score test - Enrollment 5: ' || v_message
    );

   
    pr_record_score(
        9999,
        80,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE(
        'Score test - Enrollment 9999: ' || v_message
    );
END;
/

STEP 4: Recalculate GPAs

DECLARE
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
BEGIN
    -- T12: Recalculate GPA for student 1001
    pr_recalculate_gpa(
        1001,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'GPA test - Student 1001: Old GPA = ' ||
        v_old_gpa || ', New GPA = ' || v_new_gpa
    );

    -- T13: Recalculate GPA for student 1010
    pr_recalculate_gpa(
        1010,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'GPA test - Student 1010: Old GPA = ' ||
        v_old_gpa || ', New GPA = ' || v_new_gpa
    );
END;
/

STEP 5: Course report
BEGIN
    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE(' COMPUTER SCIENCE COURSE REPORT');

    pr_course_report('Computer Science');
END;
/

STEP 6: Check logs and object validity

BEGIN
    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('===== REGISTRAR LOG COUNTS =====');

    FOR rec IN (
        SELECT action, COUNT(*) AS action_count
        FROM registrar_log
        GROUP BY action
        ORDER BY action
    )
    LOOP
        DBMS_OUTPUT.PUT_LINE(
            rec.action || ': ' || rec.action_count
        );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('===== USER_OBJECTS VALIDATION =====');

    FOR rec IN (
        SELECT object_name, object_type, status
        FROM user_objects
        WHERE object_name IN (
            'FN_LETTER_GRADE',
            'FN_STUDENT_NAME',
            'FN_SEATS_LEFT',
            'FN_STUDENT_AVERAGE',
            'FN_CAN_ENROLL',
            'PR_LOG_ACTION',
            'PR_ROUND_SCORE',
            'PR_ENROLL_STUDENT',
            'PR_RECORD_SCORE',
            'PR_RECALCULATE_GPA',
            'PR_RECALCULATE_ALL_GPAs',
            'PR_COURSE_REPORT'
        )
        ORDER BY object_type, object_name
    )
    LOOP
        DBMS_OUTPUT.PUT_LINE(
            rec.object_type || ' - ' ||
            rec.object_name || ' - ' ||
            rec.status
        );
    END LOOP;
END;
/

 STEP 7: Roll back all registration-day test changes

ROLLBACK;

STEP 8: Verify rollback

SELECT COUNT(*) AS total_enrollments
FROM enrollments;

SELECT student_id, status
FROM students
WHERE student_id = 1004;

SELECT course_id, course_code, max_students
FROM courses
WHERE course_id = 115;







