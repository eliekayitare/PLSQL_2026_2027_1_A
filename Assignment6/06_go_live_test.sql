-- ============================================================
-- ASSIGNMENT 6 - PHASE 5: GO-LIVE TEST
-- Purpose: Test validation, audit, cascade and maintenance triggers
-- Author  : Gisele Dushimimana | ID: 26710
-- ============================================================

SET SERVEROUTPUT ON;

DECLARE
    -- Original database values
    v_original_students    NUMBER;
    v_original_enrollments NUMBER;
    v_original_capacity    NUMBER;

    -- Selected IDs for tests
    v_g2_student_id        NUMBER;
    v_g4_student_id        NUMBER;
    v_g5_student_id        NUMBER;
    v_g5_enrollment_id     NUMBER;
    v_g6_student_id        NUMBER;
    v_g10_student_id       NUMBER;

    -- Test results
    v_rows                 NUMBER;
    v_count                NUMBER;
    v_inserts              NUMBER;
    v_updates              NUMBER;
    v_deletes              NUMBER;

    v_first_name           students.first_name%TYPE;
    v_last_name            students.last_name%TYPE;
    v_email                students.email%TYPE;
    v_status               students.status%TYPE;

    v_score                enrollments.score%TYPE;
    v_grade                enrollments.grade%TYPE;

    v_run_start            TIMESTAMP := SYSTIMESTAMP;

BEGIN
    DBMS_OUTPUT.PUT_LINE('================================================');
    DBMS_OUTPUT.PUT_LINE('ASSIGNMENT 6 - PHASE 5 GO-LIVE TEST');
    DBMS_OUTPUT.PUT_LINE('Author: Umuhoza Chanisse | ID: 27769');
    DBMS_OUTPUT.PUT_LINE('================================================');

    -- Save original database counts for final verification
    SELECT COUNT(*) INTO v_original_students FROM students;
    SELECT COUNT(*) INTO v_original_enrollments FROM enrollments;

    SELECT max_students
    INTO v_original_capacity
    FROM courses
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('Original students: ' || v_original_students);
    DBMS_OUTPUT.PUT_LINE('Original enrollments: ' || v_original_enrollments);
    DBMS_OUTPUT.PUT_LINE('Original course 115 capacity: ' || v_original_capacity);

    -- Select existing students for lecturer tests where
    -- the specified student IDs are missing from this database.

    SELECT MIN(student_id)
    INTO v_g4_student_id
    FROM students
    WHERE UPPER(TRIM(status)) = 'ACTIVE'
      AND student_id <> 1049;

    SELECT MIN(s.student_id)
    INTO v_g5_student_id
    FROM students s
    WHERE UPPER(TRIM(s.status)) = 'ACTIVE'
      AND NOT EXISTS (
          SELECT 1
          FROM enrollments e
          WHERE e.student_id = s.student_id
            AND e.course_id = 103
      );

    SELECT MIN(s.student_id)
    INTO v_g6_student_id
    FROM students s
    WHERE UPPER(TRIM(s.status)) = 'ACTIVE'
      AND s.gpa < 3.0
      AND NOT EXISTS (
          SELECT 1
          FROM enrollments e
          WHERE e.student_id = s.student_id
            AND e.course_id = 110
      );

    SELECT MIN(s.student_id)
    INTO v_g10_student_id
    FROM students s
    WHERE UPPER(TRIM(s.status)) = 'ACTIVE'
      AND s.student_id <> NVL(v_g5_student_id, -1)
      AND NOT EXISTS (
          SELECT 1
          FROM enrollments e
          WHERE e.student_id = s.student_id
            AND e.course_id = 115
      );

    DBMS_OUTPUT.PUT_LINE('G4 replacement student: ' || v_g4_student_id);
    DBMS_OUTPUT.PUT_LINE('G5 replacement student: ' || v_g5_student_id);
    DBMS_OUTPUT.PUT_LINE('G6 replacement student: ' || v_g6_student_id);
    DBMS_OUTPUT.PUT_LINE('G10 replacement student: ' || v_g10_student_id);

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '========== G1 ==========');

    -- G1: Recalculate grades using the score trigger
    UPDATE enrollments
    SET score = score
    WHERE score IS NOT NULL;

    v_rows := SQL%ROWCOUNT;

    DBMS_OUTPUT.PUT_LINE('G1 rows updated: ' || v_rows);

    IF v_rows = 71 THEN
        DBMS_OUTPUT.PUT_LINE('PASS: Expected 71 rows updated.');
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'DEVIATION: Lecturer expected 71 rows; actual database updated '
            || v_rows || ' rows.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '========== G2 ==========');

    -- G2: Insert student and verify automatic normalization
    BEGIN
        v_g2_student_id := STUDENT_SEQ.NEXTVAL;

        INSERT INTO students (
            student_id,
            first_name,
            last_name,
            email
        )
        VALUES (
            v_g2_student_id,
            '  jane ',
            ' DOE',
            'Jane.Doe@Email.com'
        );

        SELECT first_name, last_name, email, status
        INTO v_first_name, v_last_name, v_email, v_status
        FROM students
        WHERE student_id = v_g2_student_id;

        IF v_first_name = 'Jane'
           AND v_last_name = 'Doe'
           AND v_email = 'jane.doe@email.com'
           AND UPPER(v_status) = 'ACTIVE'
        THEN
            DBMS_OUTPUT.PUT_LINE('PASS: Student normalized correctly.');
            DBMS_OUTPUT.PUT_LINE('Student ID: ' || v_g2_student_id);
            DBMS_OUTPUT.PUT_LINE('Name: ' || v_first_name || ' ' || v_last_name);
            DBMS_OUTPUT.PUT_LINE('Email: ' || v_email);
            DBMS_OUTPUT.PUT_LINE('Status: ' || v_status);
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL: Student normalization incorrect.');
        END IF;

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('FAIL G2: ' || SQLERRM);
    END;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '========== G3 ==========');

    -- G3: Reject invalid email
    BEGIN
        INSERT INTO students (
            student_id,
            first_name,
            last_name,
            email
        )
        VALUES (
            STUDENT_SEQ.NEXTVAL,
            'Jane',
            'Invalid',
            'jane.doe-at-email'
        );

        DBMS_OUTPUT.PUT_LINE('FAIL: Invalid email was accepted.');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Invalid email rejected.');
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL G3: Unexpected error: ' || SQLERRM);
            END IF;
    END;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '========== G4 ==========');

    -- G4: Reject invalid student status
    BEGIN
        UPDATE students
        SET status = 'Expelled'
        WHERE student_id = v_g4_student_id;

        DBMS_OUTPUT.PUT_LINE('FAIL: Invalid student status accepted.');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Invalid student status rejected.');
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL G4: Unexpected error: ' || SQLERRM);
            END IF;
    END;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '========== G5 ==========');

    -- G5: Insert enrollment with automatic date and status
    BEGIN
        IF v_g5_student_id IS NULL THEN
            DBMS_OUTPUT.PUT_LINE('FAIL: No eligible student found for G5.');
        ELSE
            INSERT INTO enrollments (
                enrollment_id,
                student_id,
                course_id,
                enrollment_date,
                status
            )
            VALUES (
                ENROLLMENT_SEQ.NEXTVAL,
                v_g5_student_id,
                103,
                NULL,
                NULL
            );

            v_g5_enrollment_id := ENROLLMENT_SEQ.CURRVAL;

            SELECT COUNT(*)
            INTO v_count
            FROM enrollments
            WHERE enrollment_id = v_g5_enrollment_id
              AND enrollment_date IS NOT NULL
              AND UPPER(status) = 'ACTIVE';

            IF v_count = 1 THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Enrollment created with defaults.');
                DBMS_OUTPUT.PUT_LINE('Enrollment ID: ' || v_g5_enrollment_id);
                DBMS_OUTPUT.PUT_LINE('Student ID: ' || v_g5_student_id);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL: Enrollment defaults incorrect.');
            END IF;
        END IF;

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('FAIL G5: ' || SQLERRM);
    END;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '========== G6 ==========');

    -- G6: Reject GPA below 3.0 for a 500-level course
    BEGIN
        IF v_g6_student_id IS NULL THEN
            DBMS_OUTPUT.PUT_LINE('FAIL: No eligible student with GPA below 3.0.');
        ELSE
            INSERT INTO enrollments (
                enrollment_id,
                student_id,
                course_id,
                enrollment_date,
                status
            )
            VALUES (
                ENROLLMENT_SEQ.NEXTVAL,
                v_g6_student_id,
                110,
                SYSDATE,
                'Active'
            );

            DBMS_OUTPUT.PUT_LINE('FAIL: Low-GPA enrollment was accepted.');

        END IF;

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Low GPA rejected for 500-level course.');
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL G6: Unexpected error: ' || SQLERRM);
            END IF;
    END;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '========== G7 ==========');

    -- G7: Suspend student and cascade enrollment status
    BEGIN
        UPDATE students
        SET status = 'Suspended'
        WHERE student_id = 1049;

        v_rows := SQL%ROWCOUNT;

        SELECT COUNT(*)
        INTO v_count
        FROM enrollments
        WHERE student_id = 1049
          AND status = 'Dropped';

        IF v_rows = 1 AND v_count = 1 THEN
            DBMS_OUTPUT.PUT_LINE('PASS: Student suspended.');
            DBMS_OUTPUT.PUT_LINE('PASS: Active enrollment automatically dropped.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL: Cascade result unexpected.');
        END IF;

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('FAIL G7: ' || SQLERRM);
    END;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '========== G8 ==========');

    -- G8: Reject enrollment for suspended student
    BEGIN
        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id,
            enrollment_date,
            status
        )
        VALUES (
            ENROLLMENT_SEQ.NEXTVAL,
            1049,
            105,
            SYSDATE,
            'Active'
        );

        DBMS_OUTPUT.PUT_LINE('FAIL: Suspended student was allowed to enroll.');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Suspended student enrollment rejected.');
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL G8: Unexpected error: ' || SQLERRM);
            END IF;
    END;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '========== G9 ==========');

    -- G9: Reduce course capacity to current active enrollment count
    BEGIN
        UPDATE courses
        SET max_students = 3
        WHERE course_id = 115;

        IF SQL%ROWCOUNT = 1 THEN
            DBMS_OUTPUT.PUT_LINE('PASS: Course 115 capacity changed to 3.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL: Course 115 not found.');
        END IF;

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('FAIL G9: ' || SQLERRM);
    END;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '========== G10 ==========');

    -- G10: Reject enrollment when course is full
    BEGIN
        IF v_g10_student_id IS NULL THEN
            DBMS_OUTPUT.PUT_LINE('FAIL: No eligible student found for G10.');
        ELSE
            INSERT INTO enrollments (
                enrollment_id,
                student_id,
                course_id,
                enrollment_date,
                status
            )
            VALUES (
                ENROLLMENT_SEQ.NEXTVAL,
                v_g10_student_id,
                115,
                SYSDATE,
                'Active'
            );

            DBMS_OUTPUT.PUT_LINE('FAIL: Enrollment accepted although course is full.');
        END IF;

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Full course enrollment rejected.');
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL G10: Unexpected error: ' || SQLERRM);
            END IF;
    END;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '========== G11 ==========');

    -- G11: Reject capacity below current active enrollments
    BEGIN
        UPDATE courses
        SET max_students = 2
        WHERE course_id = 115;

        DBMS_OUTPUT.PUT_LINE('FAIL: Capacity below current enrollment accepted.');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Capacity reduction rejected.');
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL G11: Unexpected error: ' || SQLERRM);
            END IF;
    END;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '========== G12 ==========');

    -- G12: Score 87.3 should be rounded to 87.5 and grade B
    BEGIN
        IF v_g5_enrollment_id IS NULL THEN
            DBMS_OUTPUT.PUT_LINE('FAIL: G5 enrollment not available for G12.');
        ELSE
            UPDATE enrollments
            SET score = 87.3
            WHERE enrollment_id = v_g5_enrollment_id;

            SELECT score, grade
            INTO v_score, v_grade
            FROM enrollments
            WHERE enrollment_id = v_g5_enrollment_id;

            IF v_score = 87.5 AND v_grade = 'B' THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Score rounded to 87.5 and grade set to B.');
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'FAIL: Actual score=' || v_score || ', grade=' || v_grade
                );
            END IF;
        END IF;

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('FAIL G12: ' || SQLERRM);
    END;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '========== G13 ==========');

    -- G13: Reject score above 100
    BEGIN
        UPDATE enrollments
        SET score = 105
        WHERE enrollment_id = 5;

        DBMS_OUTPUT.PUT_LINE('FAIL: Invalid score was accepted.');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Score above 100 rejected.');
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL G13: Unexpected error: ' || SQLERRM);
            END IF;
    END;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '========== G14 ==========');

    -- G14: Reject direct grade modification
    BEGIN
        UPDATE enrollments
        SET grade = 'A'
        WHERE enrollment_id = 5;

        DBMS_OUTPUT.PUT_LINE('FAIL: Direct grade change was accepted.');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Direct grade change rejected.');
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL G14: Unexpected error: ' || SQLERRM);
            END IF;
    END;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '========== G15 ==========');

    -- G15: Reject deletion of a course with enrollments
    BEGIN
        DELETE FROM courses
        WHERE course_id = 101;

        DBMS_OUTPUT.PUT_LINE('FAIL: Course with enrollments was deleted.');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Course deletion rejected.');
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL G15: Unexpected error: ' || SQLERRM);
            END IF;
    END;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '========== G16 ==========');

    -- G16: Reject enrollment deletion during maintenance mode
    BEGIN
        trg_support_pkg.set_maintenance_mode(TRUE);

        BEGIN
            DELETE FROM enrollments
            WHERE enrollment_id = 75;

            DBMS_OUTPUT.PUT_LINE('FAIL: Enrollment deletion allowed during maintenance.');

        EXCEPTION
            WHEN OTHERS THEN
                trg_support_pkg.set_maintenance_mode(FALSE);

                IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                    DBMS_OUTPUT.PUT_LINE('PASS: Maintenance mode blocked deletion.');
                    DBMS_OUTPUT.PUT_LINE(SQLERRM);
                ELSE
                    DBMS_OUTPUT.PUT_LINE('FAIL G16: Unexpected error: ' || SQLERRM);
                END IF;
        END;

        -- Ensure maintenance mode is OFF
        trg_support_pkg.set_maintenance_mode(FALSE);

    EXCEPTION
        WHEN OTHERS THEN
            trg_support_pkg.set_maintenance_mode(FALSE);
            DBMS_OUTPUT.PUT_LINE('FAIL G16: ' || SQLERRM);
    END;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '========== G17 ==========');
  --=============================================================
    -- G17: Count audit records created during this test
    --=============================================================
    SELECT COUNT(*) INTO v_inserts
    FROM enrollment_audit
    WHERE action = 'I'
      AND changed_at >= v_run_start;

    SELECT COUNT(*) INTO v_updates
    FROM enrollment_audit
    WHERE action = 'U'
      AND changed_at >= v_run_start;

    SELECT COUNT(*) INTO v_deletes
    FROM enrollment_audit
    WHERE action = 'D'
      AND changed_at >= v_run_start;

    DBMS_OUTPUT.PUT_LINE('Audit INSERT records: ' || v_inserts);
    DBMS_OUTPUT.PUT_LINE('Audit UPDATE records: ' || v_updates);
    DBMS_OUTPUT.PUT_LINE('Audit DELETE records: ' || v_deletes);

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '========== AUDIT REPORT ==========');

    -- Lecturer requires report before rollback
    report_pkg.audit_report(p_since => v_run_start);

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '========== G18: ROLLBACK ==========');

    -- Roll back every test data change
    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('ROLLBACK completed.');

    -- Verify original database state
    SELECT COUNT(*) INTO v_count FROM students;

    IF v_count = v_original_students THEN
        DBMS_OUTPUT.PUT_LINE('PASS: Student count restored: ' || v_count);
    ELSE
        DBMS_OUTPUT.PUT_LINE('FAIL: Student count is ' || v_count);
    END IF;

    SELECT COUNT(*) INTO v_count FROM enrollments;

    IF v_count = v_original_enrollments THEN
        DBMS_OUTPUT.PUT_LINE('PASS: Enrollment count restored: ' || v_count);
    ELSE
        DBMS_OUTPUT.PUT_LINE('FAIL: Enrollment count is ' || v_count);
    END IF;

    SELECT max_students
    INTO v_count
    FROM courses
    WHERE course_id = 115;

    IF v_count = v_original_capacity THEN
        DBMS_OUTPUT.PUT_LINE('PASS: Course 115 capacity restored: ' || v_count);
    ELSE
        DBMS_OUTPUT.PUT_LINE('FAIL: Course 115 capacity is ' || v_count);
    END IF;

    SELECT COUNT(*)
    INTO v_count
    FROM enrollment_audit;

    IF v_count = 0 THEN
        DBMS_OUTPUT.PUT_LINE('PASS: Audit table restored to zero records.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('FAIL: Audit table contains ' || v_count || ' records.');
    END IF;

    SELECT COUNT(*)
    INTO v_count
    FROM students
    WHERE student_id = 1049
      AND status = 'Active';

    IF v_count = 1 THEN
        DBMS_OUTPUT.PUT_LINE('PASS: Student 1049 restored to Active.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('FAIL: Student 1049 status was not restored.');
    END IF;

    SELECT COUNT(*)
    INTO v_count
    FROM enrollments
    WHERE enrollment_id = 41
      AND status = 'Active';

    IF v_count = 1 THEN
        DBMS_OUTPUT.PUT_LINE('PASS: Enrollment 41 restored to Active.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('FAIL: Enrollment 41 status was not restored.');
    END IF;

    DBMS_OUTPUT.PUT_LINE('================================================');
    DBMS_OUTPUT.PUT_LINE('PHASE 5 TESTING FINISHED');
    DBMS_OUTPUT.PUT_LINE('================================================');

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        trg_support_pkg.set_maintenance_mode(FALSE);
        DBMS_OUTPUT.PUT_LINE('UNEXPECTED SCRIPT ERROR: ' || SQLERRM);
        DBMS_OUTPUT.PUT_LINE('ROLLBACK completed for safety.');
        RAISE;
END;
/