-- ============================================================
-- 06_go_live_test.sql (Phase 5.1: Go-Live Plain SQL Test)
-- AUCA Course: INSY 8311
-- NAMES:INEMA MARIE MERVEILLE
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- GO-LIVE TEST (G1 THROUGH G18)
-- ============================================================

DECLARE
    v_test_start   TIMESTAMP := SYSTIMESTAMP;
    v_g2_stu_id    students.student_id%TYPE;
    v_g5_enr_id    enrollments.enrollment_id%TYPE;
    v_first        students.first_name%TYPE;
    v_last         students.last_name%TYPE;
    v_email        students.email%TYPE;
    v_status       students.status%TYPE;
    v_enr_date     enrollments.enrollment_date%TYPE;
    v_enr_status   enrollments.status%TYPE;
    v_score        enrollments.score%TYPE;
    v_grade        enrollments.grade%TYPE;
    v_rows         NUMBER;
    v_cnt_i        NUMBER;
    v_cnt_u        NUMBER;
    v_cnt_d        NUMBER;
BEGIN

    -- G1: Sync stored grades with Rule R5
    BEGIN
        UPDATE enrollments
        SET score = score
        WHERE score IS NOT NULL;

        v_rows := SQL%ROWCOUNT;

        SELECT COUNT(*)
        INTO v_cnt_u
        FROM enrollments
        WHERE score IS NOT NULL
          AND NVL(grade, 'X') <> reg_util_pkg.letter_grade(score);

        DBMS_OUTPUT.PUT_LINE(
            'G1  : ' ||
            CASE WHEN v_cnt_u = 0 THEN 'PASS' ELSE 'FAIL' END ||
            ' - ' || v_rows || ' rows updated; remaining mismatches = ' || v_cnt_u
        );
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G1  : FAIL - ' || SQLERRM);
    END;

    -- G2: Insert student with messy names/email and NULL status
    BEGIN
        SELECT NVL(MAX(student_id), 1000) + 1
        INTO v_g2_stu_id
        FROM students;

        INSERT INTO students (student_id, first_name, last_name, email, status)
        VALUES (v_g2_stu_id, ' jane ', ' DOE', 'Jane.Doe@Email.com', NULL);

        SELECT first_name, last_name, email, status
        INTO v_first, v_last, v_email, v_status
        FROM students
        WHERE student_id = v_g2_stu_id;

        DBMS_OUTPUT.PUT_LINE(
            'G2  : PASS - ' || v_first || ' / ' || v_last ||
            ' / ' || v_email || ' / ' || v_status
        );
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G2  : FAIL - ' || SQLERRM);
    END;

    -- G3: Invalid student email (-20101)
    BEGIN
        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_g2_stu_id + 1, 'Bad', 'Email', 'jane.doe-at-email');

        DBMS_OUTPUT.PUT_LINE('G3  : FAIL');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G3  : PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G3  : FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G4: Invalid student status (-20101)
    BEGIN
        UPDATE students
        SET status = 'Expelled'
        WHERE student_id = 1001;

        DBMS_OUTPUT.PUT_LINE('G4  : FAIL');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G4  : PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G4  : FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G5: Insert enrollment without date or status (Rule R2)
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1010, 103)
        RETURNING enrollment_id INTO v_g5_enr_id;

        SELECT enrollment_date, status
        INTO v_enr_date, v_enr_status
        FROM enrollments
        WHERE enrollment_id = v_g5_enr_id;

        DBMS_OUTPUT.PUT_LINE(
            'G5  : PASS - ID ' || v_g5_enr_id ||
            ', date ' || TO_CHAR(v_enr_date, 'YYYY-MM-DD') ||
            ', status ' || v_enr_status
        );
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G5  : FAIL - ' || SQLERRM);
    END;

    -- G6: 500-level course with GPA < 3.0 (-20109)
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1016, 110);

        DBMS_OUTPUT.PUT_LINE('G6  : FAIL');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G6  : PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G6  : FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G7: Student status change cascades to Dropped (Rule R8)
    BEGIN
        UPDATE students
        SET status = 'Suspended'
        WHERE student_id = 1049;

        SELECT COUNT(*)
        INTO v_rows
        FROM enrollments
        WHERE student_id = 1049
          AND status = 'Dropped';

        DBMS_OUTPUT.PUT_LINE('G7  : PASS - ' || v_rows || ' enrollment(s) Dropped');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G7  : FAIL - ' || SQLERRM);
    END;

    -- G8: Non-Active student enrollment (-20102)
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1049, 105);

        DBMS_OUTPUT.PUT_LINE('G8  : FAIL');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE('G8  : PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G8  : FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G9: Set course 115 max_students = 3
    BEGIN
        UPDATE courses
        SET max_students = 3
        WHERE course_id = 115;

        DBMS_OUTPUT.PUT_LINE('G9  : PASS - max_students = 3');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G9  : FAIL - ' || SQLERRM);
    END;

    -- G10: Full course insert (-20103)
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1020, 115);

        DBMS_OUTPUT.PUT_LINE('G10 : FAIL');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('G10 : PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G10 : FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G11: Lower course 115 max_students below Active count (-20107)
    BEGIN
        UPDATE courses
        SET max_students = 2
        WHERE course_id = 115;

        DBMS_OUTPUT.PUT_LINE('G11 : FAIL');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G11 : PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G11 : FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G12: Update G5 enrollment score = 87.3 -> 87.5 (B)
    BEGIN
        UPDATE enrollments
        SET score = 87.3
        WHERE enrollment_id = v_g5_enr_id;

        SELECT score, grade
        INTO v_score, v_grade
        FROM enrollments
        WHERE enrollment_id = v_g5_enr_id;

        DBMS_OUTPUT.PUT_LINE(
            'G12 : PASS - ' || TO_CHAR(v_score, 'FM990.0') || ', grade ' || v_grade
        );
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G12 : FAIL - ' || SQLERRM);
    END;

    -- G13: Invalid score 105 (-20104)
    BEGIN
        UPDATE enrollments
        SET score = 105
        WHERE enrollment_id = 5;

        DBMS_OUTPUT.PUT_LINE('G13 : FAIL');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('G13 : PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G13 : FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G14: Direct grade change (-20105)
    BEGIN
        UPDATE enrollments
        SET grade = 'A'
        WHERE enrollment_id = 5;

        DBMS_OUTPUT.PUT_LINE('G14 : FAIL');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                DBMS_OUTPUT.PUT_LINE('G14 : PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G14 : FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G15: Delete course 101 (-20106)
    BEGIN
        DELETE FROM courses
        WHERE course_id = 101;

        DBMS_OUTPUT.PUT_LINE('G15 : FAIL');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                DBMS_OUTPUT.PUT_LINE('G15 : PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G15 : FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G16: Maintenance mode (-20108)
    BEGIN
        trg_support_pkg.set_maintenance_mode(TRUE);

        BEGIN
            DELETE FROM enrollments
            WHERE enrollment_id = 75;

            DBMS_OUTPUT.PUT_LINE('G16 : FAIL');
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                    DBMS_OUTPUT.PUT_LINE('G16 : PASS - ' || SQLERRM);
                ELSE
                    DBMS_OUTPUT.PUT_LINE('G16 : FAIL - ' || SQLERRM);
                END IF;
        END;

        trg_support_pkg.set_maintenance_mode(FALSE);
    END;

    -- G17: Count audit rows by action
    SELECT
        COUNT(CASE WHEN action = 'I' THEN 1 END),
        COUNT(CASE WHEN action = 'U' THEN 1 END),
        COUNT(CASE WHEN action = 'D' THEN 1 END)
    INTO v_cnt_i, v_cnt_u, v_cnt_d
    FROM enrollment_audit
    WHERE changed_at >= v_test_start;

    DBMS_OUTPUT.PUT_LINE('G17 : I = ' || v_cnt_i || ', U = ' || v_cnt_u || ', D = ' || v_cnt_d);

