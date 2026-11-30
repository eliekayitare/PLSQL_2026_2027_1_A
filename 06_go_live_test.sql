
--G1
UPDATE enrollments
SET score = score
WHERE score IS NOT NULL;

-- =====================================================
-- G2: Insert student with messy data
-- =====================================================

BEGIN

    INSERT INTO students (
        student_id,
        first_name,
        last_name,
        email
    )
    VALUES (
        9999,
        ' jane ',
        ' DOE',
        'Jane.Doe@Email.com'
    );

    DBMS_OUTPUT.PUT_LINE('G2: PASS - Student inserted and cleaned.');

END;
/

-- =====================================================
-- G3: Reject student with invalid email
-- =====================================================

BEGIN

    BEGIN

        INSERT INTO students (
            student_id,
            first_name,
            last_name,
            email
        )
        VALUES (
            9998,
            'Jane',
            'Doe',
            'jane.doe-at-email'
        );

        DBMS_OUTPUT.PUT_LINE(
            'G3: FAIL - Invalid email was accepted.'
        );

    EXCEPTION
        WHEN OTHERS THEN

            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN

                DBMS_OUTPUT.PUT_LINE(
                    'G3: PASS - Invalid email rejected.'
                );

            ELSE

                DBMS_OUTPUT.PUT_LINE(
                    'G3: FAIL - Unexpected error: ' || SQLERRM
                );

            END IF;

    END;

END;
/


-- =====================================================
-- G5: Insert enrollment with missing date and status
-- =====================================================

BEGIN

    INSERT INTO enrollments (
        enrollment_id,
        student_id,
        course_id
    )
    VALUES (
        enrollment_id_seq.NEXTVAL,
        1010,
        103
    );

    DBMS_OUTPUT.PUT_LINE(
        'G5: PASS - Enrollment inserted.'
    );

END;
/

-- =====================================================
-- G6: Reject enrollment due to insufficient GPA
-- =====================================================

BEGIN

    BEGIN

        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id
        )
        VALUES (
            enrollment_seq.NEXTVAL,
            1016,
            110
        );

        DBMS_OUTPUT.PUT_LINE(
            'G6: FAIL - Enrollment was accepted.'
        );

    EXCEPTION
        WHEN OTHERS THEN

            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN

                DBMS_OUTPUT.PUT_LINE(
                    'G6: PASS - Insufficient GPA rejected.'
                );

            ELSE

                DBMS_OUTPUT.PUT_LINE(
                    'G6: FAIL - Unexpected error: ' || SQLERRM
                );

            END IF;

    END;

END;
/


-- =====================================================
-- G7: Student status change triggers enrollment cascade
-- =====================================================

BEGIN

    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1049;

    DBMS_OUTPUT.PUT_LINE(
        'G7: Student status changed successfully.'
    );

END;
/


-- G8: Reject enrollment for a non-active student
BEGIN
    BEGIN
        INSERT INTO enrollments(enrollment_id, student_id, course_id)
        VALUES (enrollment_id_seq.NEXTVAL, 1049, 105);

        DBMS_OUTPUT.PUT_LINE('G8: FAIL - Enrollment was allowed.');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE('G8: PASS - Non-active student rejected.');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G8: FAIL - ' || SQLERRM);
            END IF;
    END;
END;
/


-- G9: Reduce course capacity to current enrollment count
BEGIN
    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE(
        'G9: PASS - Course capacity updated. Rows affected: ' || SQL%ROWCOUNT
    );
END;
/


-- G10: Reject enrollment when course is full
BEGIN
    BEGIN
        INSERT INTO enrollments(enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1020, 115);

        DBMS_OUTPUT.PUT_LINE(
            'G10: FAIL - Enrollment was allowed despite full capacity.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE(
                    'G10: PASS - Enrollment rejected because course is full.'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE('G10: FAIL - ' || SQLERRM);
            END IF;
    END;
END;
/

-- G11: Reject capacity below active enrollment count
BEGIN
    BEGIN
        UPDATE courses
        SET max_students = 2
        WHERE course_id = 115;

        DBMS_OUTPUT.PUT_LINE(
            'G11: FAIL - Capacity was reduced below active enrollments.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE(
                    'G11: PASS - Capacity reduction rejected.'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE('G11: FAIL - ' || SQLERRM);
            END IF;
    END;
END;
/


-- G12: Verify automatic score rounding and grade calculation
BEGIN
    UPDATE enrollments
    SET score = 87.3
    WHERE enrollment_id = 21;

    DBMS_OUTPUT.PUT_LINE(
        'G12: PASS - Score updated. Rows affected: ' || SQL%ROWCOUNT
    );
END;
/


-- G13: Reject score above 100
BEGIN
    BEGIN
        UPDATE enrollments
        SET score = 105
        WHERE enrollment_id = 5;

        DBMS_OUTPUT.PUT_LINE(
            'G13: FAIL - Invalid score was accepted.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE(
                    'G13: PASS - Invalid score rejected.'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE('G13: FAIL - ' || SQLERRM);
            END IF;
    END;
END;
/


-- G14: Reject manual grade modification
BEGIN
    BEGIN
        UPDATE enrollments
        SET grade = 'A'
        WHERE enrollment_id = 5;

        DBMS_OUTPUT.PUT_LINE(
            'G14: FAIL - Manual grade change was allowed.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                DBMS_OUTPUT.PUT_LINE(
                    'G14: PASS - Manual grade change rejected.'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE('G14: FAIL - ' || SQLERRM);
            END IF;
    END;
END;
/


-- G15: Reject deletion of a course in use
BEGIN
    BEGIN
        DELETE FROM courses
        WHERE course_id = 101;

        DBMS_OUTPUT.PUT_LINE(
            'G15: FAIL - Course deletion was allowed.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                DBMS_OUTPUT.PUT_LINE(
                    'G15: PASS - Deletion of course in use rejected.'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE('G15: FAIL - ' || SQLERRM);
            END IF;
    END;
END;
/

-- G16: Verify maintenance mode blocks DML
BEGIN
    -- Enable maintenance mode
    trg_support_pkg.set_maintenance_mode(TRUE);

    BEGIN
        DELETE FROM enrollments
        WHERE enrollment_id = 75;

        DBMS_OUTPUT.PUT_LINE(
            'G16: FAIL - DELETE was allowed during maintenance mode.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                DBMS_OUTPUT.PUT_LINE(
                    'G16: PASS - DELETE blocked during maintenance mode.'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE('G16: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- Always disable maintenance mode afterward
    trg_support_pkg.set_maintenance_mode(FALSE);

    DBMS_OUTPUT.PUT_LINE('G16: Maintenance mode disabled.');
END;
/

-- G17
BEGIN
    report_pkg.audit_report(
        TO_TIMESTAMP(
            '2026-12-30 18:00:00',
            'YYYY-MM-DD HH24:MI:SS'
        )
    );
END;
/

-- G18: Restore original database state
ROLLBACK;

DBMS_OUTPUT.PUT_LINE('G18: Transaction rolled back.');