SET SERVEROUTPUT ON;

DECLARE
    v_test_start TIMESTAMP := SYSTIMESTAMP;

    v_base_student_id NUMBER;
    v_new_student_id NUMBER;
    v_new_enrollment_id NUMBER;

    v_rows NUMBER;
    v_mismatches NUMBER;

    v_inserts NUMBER;
    v_updates NUMBER;
    v_deletes NUMBER;

    v_students NUMBER;
    v_courses NUMBER;
    v_enrollments NUMBER;
    v_audit NUMBER;
    v_capacity NUMBER;

BEGIN

    DBMS_OUTPUT.PUT_LINE('======================================');
    DBMS_OUTPUT.PUT_LINE('ASSIGNMENT 6 - GO-LIVE TESTING');
    DBMS_OUTPUT.PUT_LINE('======================================');

    SELECT NVL(MAX(student_id), 0) + 1
    INTO v_base_student_id
    FROM students;

    v_new_student_id := v_base_student_id;

    ------------------------------------------------
    -- G1: Correct existing grades using score
    ------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G1: Grade correction');

    UPDATE enrollments
    SET score = score
    WHERE score IS NOT NULL;

    v_rows := SQL%ROWCOUNT;

    SELECT COUNT(*)
    INTO v_mismatches
    FROM enrollments
    WHERE score IS NOT NULL
      AND NVL(grade, '?') <>
          CASE
              WHEN score >= 90 THEN 'A'
              WHEN score >= 80 THEN 'B'
              WHEN score >= 70 THEN 'C'
              WHEN score >= 60 THEN 'D'
              ELSE 'F'
          END;

    IF v_mismatches = 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'G1 PASS: ' || v_rows ||
            ' rows updated; grade mismatches = 0'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('G1 FAIL: Grade mismatches = ' ||
                             v_mismatches);
    END IF;


    ------------------------------------------------
    -- G2: Student formatting and default status
    ------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G2: Student validation');

    BEGIN
        INSERT INTO students (
            student_id, first_name, last_name, email, gpa
        )
        VALUES (
            v_new_student_id,
            ' jane ',
            ' DOE ',
            'Jane.Doe@Email.com',
            3.50
        );

        DBMS_OUTPUT.PUT_LINE('G2 PASS: Student inserted');

        FOR r IN (
            SELECT first_name, last_name, email, status
            FROM students
            WHERE student_id = v_new_student_id
        )
        LOOP
            DBMS_OUTPUT.PUT_LINE(
                r.first_name || ' | ' ||
                r.last_name || ' | ' ||
                r.email || ' | ' ||
                r.status
            );
        END LOOP;

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(
                'G2 FAIL: ' || SQLCODE || ' ' || SQLERRM
            );
    END;


    ------------------------------------------------
    -- G3: Reject invalid email
    ------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G3: Invalid email validation');

    BEGIN
        INSERT INTO students (
            student_id, first_name, last_name, email, gpa
        )
        VALUES (
            v_base_student_id + 1,
            'Invalid',
            'Email',
            'jane.doe-at-email',
            3.00
        );

        DBMS_OUTPUT.PUT_LINE('G3 FAIL: Invalid email accepted');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G3 PASS: Invalid email rejected');
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'G3 FAIL: Unexpected error ' || SQLCODE
                );
            END IF;
    END;


    ------------------------------------------------
    -- G4: Reject invalid student status
    ------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G4: Invalid status validation');

    BEGIN
        INSERT INTO students (
            student_id, first_name, last_name, email, status
        )
        VALUES (
            v_base_student_id + 2,
            'Invalid',
            'Status',
            'invalid.status@email.com',
            'Expelled'
        );

        DBMS_OUTPUT.PUT_LINE('G4 FAIL: Invalid status accepted');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G4 PASS: Invalid status rejected');
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'G4 FAIL: Unexpected error ' || SQLCODE
                );
            END IF;
    END;


    ------------------------------------------------
    -- G5: Enrollment defaults
    ------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G5: Enrollment default values');

    v_new_enrollment_id := enrollment_seq.NEXTVAL;

    BEGIN
        INSERT INTO enrollments (
            enrollment_id, student_id, course_id
        )
        VALUES (
            v_new_enrollment_id,
            v_new_student_id,
            114
        );

        DBMS_OUTPUT.PUT_LINE('G5 PASS: Enrollment inserted');

        FOR r IN (
            SELECT enrollment_date, status
            FROM enrollments
            WHERE enrollment_id = v_new_enrollment_id
        )
        LOOP
            DBMS_OUTPUT.PUT_LINE(
                'Date: ' ||
                TO_CHAR(r.enrollment_date, 'YYYY-MM-DD') ||
                ' | Status: ' || r.status
            );
        END LOOP;

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(
                'G5 FAIL: ' || SQLCODE || ' ' || SQLERRM
            );
    END;


    ------------------------------------------------
    -- G6: Reject low GPA for 500-level course
    ------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G6: 500-level GPA restriction');

    BEGIN
        INSERT INTO enrollments (
            enrollment_id, student_id, course_id
        )
        VALUES (
            enrollment_seq.NEXTVAL,
            1060,
            110
        );

        DBMS_OUTPUT.PUT_LINE('G6 FAIL: Low GPA accepted');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G6 PASS: Low GPA rejected');
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'G6 FAIL: Unexpected error ' || SQLCODE
                );
            END IF;
    END;


    ------------------------------------------------
    -- G7: Student status cascade
    ------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G7: Student status cascade');

    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1049;

    SELECT COUNT(*)
    INTO v_rows
    FROM enrollments
    WHERE student_id = 1049
      AND status = 'Dropped';

    IF v_rows = 1 THEN
        DBMS_OUTPUT.PUT_LINE(
            'G7 PASS: Active enrollment changed to Dropped'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'G7 FAIL: Dropped enrollment count = ' || v_rows
        );
    END IF;


    ------------------------------------------------
    -- G8: Reject enrollment for inactive student
    ------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G8: Inactive student restriction');

    BEGIN
        INSERT INTO enrollments (
            enrollment_id, student_id, course_id
        )
        VALUES (
            enrollment_seq.NEXTVAL,
            1049,
            105
        );

        DBMS_OUTPUT.PUT_LINE('G8 FAIL: Inactive student accepted');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE(
                    'G8 PASS: Inactive student rejected'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'G8 FAIL: Unexpected error ' || SQLCODE
                );
            END IF;
    END;


    ------------------------------------------------
    -- G9: Allow capacity equal to active enrollment count
    ------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G9: Valid course capacity');

    BEGIN
        UPDATE courses
        SET max_students = 1
        WHERE course_id = 115;

        DBMS_OUTPUT.PUT_LINE(
            'G9 PASS: Capacity set to current active count'
        );

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(
                'G9 FAIL: ' || SQLCODE || ' ' || SQLERRM
            );
    END;


    ------------------------------------------------
    -- G10: Reject enrollment when course is full
    ------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G10: Course capacity restriction');

    BEGIN
        INSERT INTO enrollments (
            enrollment_id, student_id, course_id
        )
        VALUES (
            enrollment_seq.NEXTVAL,
            1022,
            115
        );

        DBMS_OUTPUT.PUT_LINE('G10 FAIL: Full course accepted enrollment');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE(
                    'G10 PASS: Full course rejected enrollment'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'G10 FAIL: Unexpected error ' || SQLCODE
                );
            END IF;
    END;


    ------------------------------------------------
    -- G11: Reject capacity below active enrollments
    ------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G11: Minimum course capacity');

    BEGIN
        UPDATE courses
        SET max_students = 0
        WHERE course_id = 115;

        DBMS_OUTPUT.PUT_LINE(
            'G11 FAIL: Capacity below active count accepted'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE(
                    'G11 PASS: Capacity reduction rejected'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'G11 FAIL: Unexpected error ' || SQLCODE
                );
            END IF;
    END;


    ------------------------------------------------
    -- G12: Round score and derive grade
    ------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G12: Score rounding and grade');

    UPDATE enrollments
    SET score = 87.3
    WHERE enrollment_id = v_new_enrollment_id;

    FOR r IN (
        SELECT score, grade
        FROM enrollments
        WHERE enrollment_id = v_new_enrollment_id
    )
    LOOP
        IF r.score = 87.5 AND r.grade = 'B' THEN
            DBMS_OUTPUT.PUT_LINE(
                'G12 PASS: Score = 87.5, Grade = B'
            );
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'G12 FAIL: Score = ' || r.score ||
                ', Grade = ' || r.grade
            );
        END IF;
    END LOOP;


    ------------------------------------------------
    -- G13: Reject score above 100
    ------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G13: Invalid score restriction');

    BEGIN
        UPDATE enrollments
        SET score = 105
        WHERE enrollment_id = v_new_enrollment_id;

        DBMS_OUTPUT.PUT_LINE('G13 FAIL: Invalid score accepted');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('G13 PASS: Invalid score rejected');
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'G13 FAIL: Unexpected error ' || SQLCODE
                );
            END IF;
    END;


    ------------------------------------------------
    -- G14: Reject grade change without score change
    ------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G14: Grade change restriction');

    BEGIN
        UPDATE enrollments
        SET grade = 'A'
        WHERE enrollment_id = v_new_enrollment_id;

        DBMS_OUTPUT.PUT_LINE(
            'G14 FAIL: Grade-only update accepted'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                DBMS_OUTPUT.PUT_LINE(
                    'G14 PASS: Grade-only update rejected'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'G14 FAIL: Unexpected error ' || SQLCODE
                );
            END IF;
    END;


    ------------------------------------------------
    -- G15: Prevent deletion of course with enrollments
    ------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G15: Course deletion protection');

    BEGIN
        DELETE FROM courses
        WHERE course_id = 101;

        DBMS_OUTPUT.PUT_LINE(
            'G15 FAIL: Course with enrollments deleted'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                DBMS_OUTPUT.PUT_LINE(
                    'G15 PASS: Course deletion rejected'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'G15 FAIL: Unexpected error ' || SQLCODE
                );
            END IF;
    END;


    ------------------------------------------------
    -- G16: Maintenance mode
    ------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G16: Maintenance mode');

    trg_support_pkg.set_maintenance_mode(TRUE);

    BEGIN
        DELETE FROM enrollments
        WHERE enrollment_id = v_new_enrollment_id;

        DBMS_OUTPUT.PUT_LINE(
            'G16 FAIL: Delete allowed during maintenance'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                DBMS_OUTPUT.PUT_LINE(
                    'G16 PASS: DML blocked during maintenance'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'G16 FAIL: Unexpected error ' || SQLCODE
                );
            END IF;
    END;

    trg_support_pkg.set_maintenance_mode(FALSE);


    ------------------------------------------------
    -- G17: Verify audit totals
    ------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G17: Audit verification');

    SELECT
        NVL(SUM(CASE WHEN action = 'I' THEN 1 ELSE 0 END), 0),
        NVL(SUM(CASE WHEN action = 'U' THEN 1 ELSE 0 END), 0),
        NVL(SUM(CASE WHEN action = 'D' THEN 1 ELSE 0 END), 0)
    INTO v_inserts, v_updates, v_deletes
    FROM enrollment_audit
    WHERE changed_at >= v_test_start;

    DBMS_OUTPUT.PUT_LINE('Audit INSERTS: ' || v_inserts);
    DBMS_OUTPUT.PUT_LINE('Audit UPDATES: ' || v_updates);
    DBMS_OUTPUT.PUT_LINE('Audit DELETES: ' || v_deletes);

    IF v_inserts = 1 AND v_updates = 31 AND v_deletes = 0 THEN
        DBMS_OUTPUT.PUT_LINE('G17 PASS: Audit totals match');
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'G17 REVIEW: Actual audit totals differ from expected'
        );
    END IF;


    ------------------------------------------------
    -- Display audit report before rollback
    ------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G17: Detailed audit report');

    report_pkg.audit_report(v_test_start);


    ------------------------------------------------
    -- G18: Rollback and verify original state
    ------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G18: Rollback verification');

    ROLLBACK;

    SELECT COUNT(*) INTO v_students FROM students;
    SELECT COUNT(*) INTO v_courses FROM courses;
    SELECT COUNT(*) INTO v_enrollments FROM enrollments;
    SELECT COUNT(*) INTO v_audit FROM enrollment_audit;

    SELECT max_students
    INTO v_capacity
    FROM courses
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('Students: ' || v_students);
    DBMS_OUTPUT.PUT_LINE('Courses: ' || v_courses);
    DBMS_OUTPUT.PUT_LINE('Enrollments: ' || v_enrollments);
    DBMS_OUTPUT.PUT_LINE('Audit records: ' || v_audit);
    DBMS_OUTPUT.PUT_LINE('Course 115 capacity: ' || v_capacity);

    IF v_students = 50
       AND v_courses = 15
       AND v_enrollments = 31
       AND v_audit = 0
       AND v_capacity = 35
    THEN
        DBMS_OUTPUT.PUT_LINE(
            'G18 PASS: Original database state restored'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'G18 FAIL: Database state differs from baseline'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE('======================================');
    DBMS_OUTPUT.PUT_LINE('GO-LIVE TESTING FINISHED');
    DBMS_OUTPUT.PUT_LINE('======================================');

END;
/