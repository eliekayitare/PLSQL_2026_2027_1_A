File: 06_go_live_test.sql
-- Phase 5.1: Go-Live plain-SQL verification suite (G1-G18)
-- ============================================================================
author:murisa francine
SET SERVEROUTPUT ON 

DECLARE
    v_start_ts    TIMESTAMP := SYSTIMESTAMP;
    v_cnt         NUMBER;
    v_mismatch    NUMBER;
    v_fn          VARCHAR2(100);
    v_ln          VARCHAR2(100);
    v_em          VARCHAR2(150);
    v_st          VARCHAR2(30);
    v_dt          DATE;
    v_enr_g5_id   enrollments.enrollment_id%TYPE;
    v_sc          NUMBER;
    v_gr          VARCHAR2(5);
    v_ins_cnt     NUMBER;
    v_upd_cnt     NUMBER;
    v_del_cnt     NUMBER;
    v_enr_total   NUMBER;
    v_stu_total   NUMBER;
    v_c115_seats  NUMBER;
    v_aud_total   NUMBER;
BEGIN
    -- G1: Touch scores on graded enrollments
    BEGIN
        UPDATE enrollments
        SET score = score
        WHERE score IS NOT NULL;

        v_cnt := SQL%ROWCOUNT;

        SELECT COUNT(*)
        INTO v_mismatch
        FROM enrollments
        WHERE score IS NOT NULL
          AND NVL(grade, '!') <> reg_util_pkg.letter_grade(score);

        IF v_mismatch = 0 THEN
            DBMS_OUTPUT.PUT_LINE('G1: PASS (' || v_cnt || ' rows updated, 0 grade mismatches)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G1: FAIL (mismatches=' || v_mismatch || ')');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G1: FAIL - ' || SQLERRM);
    END;

    -- G2: Insert student with mixed case name/email and no status
    BEGIN
        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (9901, 'jane', 'DOE', 'Jane.Doe@Email.com');

        SELECT first_name, last_name, email, status
        INTO v_fn, v_ln, v_em, v_st
        FROM students
        WHERE student_id = 9901;

        IF v_fn = 'Jane' AND v_ln = 'Doe' AND v_em = 'jane.doe@email.com' AND v_st = 'Active' THEN
            DBMS_OUTPUT.PUT_LINE('G2: PASS (' || v_fn || ' / ' || v_ln || ' / ' || v_em || ' / ' || v_st || ')');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G2: FAIL (' || v_fn || ' / ' || v_ln || ' / ' || v_em || ' / ' || v_st || ')');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G2: FAIL - ' || SQLERRM);
    END;

    -- G3: Invalid email -> -20101
    BEGIN
        INSERT INTO students (student_id, first_name, last_name, email, status)
        VALUES (9902, 'Test', 'User', 'jane.doe-at-email', 'Active');
        DBMS_OUTPUT.PUT_LINE('G3: FAIL (no error raised)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G3: PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G3: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G4: Invalid status 'Expelled' -> -20101
    BEGIN
        UPDATE students
        SET status = 'Expelled'
        WHERE student_id = 1001;
        DBMS_OUTPUT.PUT_LINE('G4: FAIL (no error raised)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G4: PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G4: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G5: Insert enrollment for student 1010, course 103, no date or status
    BEGIN
        INSERT INTO enrollments (student_id, course_id)
        VALUES (1010, 103);

        SELECT enrollment_id, enrollment_date, status
        INTO v_enr_g5_id, v_dt, v_st
        FROM enrollments
        WHERE student_id = 1010
          AND course_id = 103;

        IF v_dt = TRUNC(SYSDATE) AND v_st = 'Active' THEN
            DBMS_OUTPUT.PUT_LINE('G5: PASS (ID=' || v_enr_g5_id || ', date=' || TO_CHAR(v_dt, 'YYYY-MM-DD') || ', status=' || v_st || ')');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G5: FAIL (date=' || TO_CHAR(v_dt, 'YYYY-MM-DD') || ', status=' || v_st || ')');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G5: FAIL - ' || SQLERRM);
    END;

    -- G6: Student 1016 into course 110 -> -20109
    BEGIN
        INSERT INTO enrollments (student_id, course_id)
        VALUES (1016, 110);
        DBMS_OUTPUT.PUT_LINE('G6: FAIL (no error raised)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G6: PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G6: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G7: Update student 1049 status to 'Suspended' -> cascade drops active enrollment(s)
    BEGIN
        UPDATE students
        SET status = 'Suspended'
        WHERE student_id = 1049;
        DBMS_OUTPUT.PUT_LINE('G7: PASS (check cascade output above)');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G7: FAIL - ' || SQLERRM);
    END;

    -- G8: Insert enrollment for student 1049, course 105 -> -20102
    BEGIN
        INSERT INTO enrollments (student_id, course_id)
        VALUES (1049, 105);
        DBMS_OUTPUT.PUT_LINE('G8: FAIL (no error raised)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE('G8: PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G8: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G9: Update course 115 max_students = 3
    BEGIN
        UPDATE courses
        SET max_students = 3
        WHERE course_id = 115;
        DBMS_OUTPUT.PUT_LINE('G9: PASS (rows=' || SQL%ROWCOUNT || ')');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G9: FAIL - ' || SQLERRM);
    END;

    -- G10: Insert student 1020 into course 115 -> -20103
    BEGIN
        INSERT INTO enrollments (student_id, course_id)
        VALUES (1020, 115);
        DBMS_OUTPUT.PUT_LINE('G10: FAIL (no error raised)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('G10: PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G10: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G11: Update course 115 max_students = 2 -> -20107
    BEGIN
        UPDATE courses
        SET max_students = 2
        WHERE course_id = 115;
        DBMS_OUTPUT.PUT_LINE('G11: FAIL (no error raised)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G11: PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G11: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G12: Update G5 enrollment score = 87.3 -> 87.5, grade B
    BEGIN
        UPDATE enrollments
        SET score = 87.3
        WHERE enrollment_id = v_enr_g5_id;

        SELECT score, grade
        INTO v_sc, v_gr
        FROM enrollments
        WHERE enrollment_id = v_enr_g5_id;

        IF v_sc = 87.5 AND v_gr = 'B' THEN
            DBMS_OUTPUT.PUT_LINE('G12: PASS (score=' || v_sc || ', grade=' || v_gr || ')');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G12: FAIL (score=' || v_sc || ', grade=' || v_gr || ')');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G12: FAIL - ' || SQLERRM);
    END;

    -- G13: Update enrollment 5 score = 105 -> -20104
    BEGIN
        UPDATE enrollments
        SET score = 105
        WHERE enrollment_id = 5;
        DBMS_OUTPUT.PUT_LINE('G13: FAIL (no error raised)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('G13: PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G13: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G14: Update enrollment 5 grade = 'A' directly -> -20105
    BEGIN
        UPDATE enrollments
        SET grade = 'A'
        WHERE enrollment_id = 5;
        DBMS_OUTPUT.PUT_LINE('G14: FAIL (no error raised)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                DBMS_OUTPUT.PUT_LINE('G14: PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G14: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G15: Delete
    BEGIN
        DELETE FROM courses
        WHERE course_id = 101;
        DBMS_OUTPUT.PUT_LINE('G15: FAIL (no error raised)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                DBMS_OUTPUT.PUT_LINE('G15: PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G15: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G16: Maintenance mode ON, delete enrollment 75 -> -20108, maintenance mode OFF
    BEGIN
        trg_support_pkg.set_maintenance_mode(TRUE);
        BEGIN
            DELETE FROM enrollments
            WHERE enrollment_id = 75;
            DBMS_OUTPUT.PUT_LINE('G16: FAIL (no error raised)');
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                    DBMS_OUTPUT.PUT_LINE('G16: PASS (' || SQLCODE || ')');
                ELSE
                    DBMS_OUTPUT.PUT_LINE('G16: FAIL - ' || SQLERRM);
                END IF;
        END;
        trg_support_pkg.set_maintenance_mode(FALSE);
    END;

    -- G17: Count ENROLLMENT_AUDIT rows by action in this run
    SELECT
        COUNT(CASE WHEN action = 'I' THEN 1 END),
        COUNT(CASE WHEN action = 'U' THEN 1 END),
        COUNT(CASE WHEN action = 'D' THEN 1 END)
    INTO v_ins_cnt, v_upd_cnt, v_del_cnt
    FROM enrollment_audit
    WHERE changed_at >= v_start_ts;

    DBMS_OUTPUT.PUT_LINE('G17: I=' || v_ins_cnt || ', U=' || v_upd_cnt || ', D=' || v_del_cnt);

    
    report_pkg.audit_report(v_start_ts);

    -- G18: Rollback and verify clean state
    ROLLBACK;

    SELECT COUNT(*) INTO v_enr_total FROM enrollments;
    SELECT COUNT(*) INTO v_stu_total FROM students;
    SELECT max_students INTO v_c115_seats FROM courses WHERE course_id = 115;
    SELECT COUNT(*) INTO v_aud_total FROM enrollment_audit;

    DBMS_OUTPUT.PUT_LINE(
        'G18: enrollments=' || v_enr_total ||
        ', students=' || v_stu_total ||
        ', course_115_max=' || v_c115_seats ||
        ', audit_rows=' || v_aud_total
    );
END;
/
