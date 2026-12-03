--------------------------------------------------------------------------------
-- Script: 06_go_live_test.sql
-- Purpose: Single-transaction Go-Live plain-SQL test (G1-G18) ending in ROLLBACK
-- Author: Atuheire Jean Fiacre | ID: 27391
--------------------------------------------------------------------------------

SET SERVEROUTPUT ON;
SET LINESIZE 200;
SET PAGESIZE 100;

-- Prepare test preconditions inside transaction
UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
UPDATE courses  SET max_students = 3 WHERE course_id = 115;

DECLARE
    v_start_ts TIMESTAMP := SYSTIMESTAMP;
    v_rows     NUMBER;
    v_g5_id    enrollments.enrollment_id%TYPE;
    v_c101_id  courses.course_id%TYPE;
    v_e75_id   enrollments.enrollment_id%TYPE;
    v_e5_id    enrollments.enrollment_id%TYPE;
    v_c110_id  courses.course_id%TYPE;
    v_c103_id  courses.course_id%TYPE;
    v_c104_id  courses.course_id%TYPE;
    v_c115_id  courses.course_id%TYPE;
    v_mismatch NUMBER;
BEGIN
    SELECT course_id INTO v_c103_id FROM courses WHERE course_code = 'CS202' OR course_id = 103 AND ROWNUM = 1;
    SELECT course_id INTO v_c110_id FROM courses WHERE course_id = 110;
    SELECT course_id INTO v_c104_id FROM courses WHERE course_id = 104;
    SELECT course_id INTO v_c115_id FROM courses WHERE course_id = 115;
    SELECT course_id INTO v_c101_id FROM courses WHERE course_id = 101;
    SELECT MIN(enrollment_id) INTO v_e5_id FROM enrollments WHERE enrollment_id = 5;
    SELECT MAX(enrollment_id) INTO v_e75_id FROM enrollments;

    -- G1: UPDATE enrollments SET score = score WHERE score IS NOT NULL
    BEGIN
        UPDATE enrollments
        SET score = score
        WHERE score IS NOT NULL;
        v_rows := SQL%ROWCOUNT;

        SELECT COUNT(*)
        INTO v_mismatch
        FROM enrollments
        WHERE score IS NOT NULL
          AND NVL(grade, '?') <> CASE
                WHEN score >= 90 THEN 'A'
                WHEN score >= 80 THEN 'B'
                WHEN score >= 70 THEN 'C'
                WHEN score >= 60 THEN 'D'
                ELSE 'F'
              END;

        DBMS_OUTPUT.PUT_LINE('G1: updated=' || v_rows || ', mismatches_left=' || v_mismatch);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G1 FAIL: ' || SQLERRM);
    END;

    -- G2: INSERT student jane / DOE / Jane.Doe@Email.com, no status
    BEGIN
        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (
            (SELECT NVL(MAX(student_id), 0) + 1 FROM students),
            'jane', 'DOE', 'Jane.Doe@Email.com'
        );
        DBMS_OUTPUT.PUT_LINE('G2: PASS');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G2 FAIL: ' || SQLERRM);
    END;

    -- G3: INSERT student with invalid email 'jane.doe-at-email' -> -20101
    BEGIN
        INSERT INTO students (student_id, first_name, last_name, email, status)
        VALUES (
            (SELECT NVL(MAX(student_id), 0) + 1 FROM students),
            'Test', 'User', 'jane.doe-at-email', 'Active'
        );
        DBMS_OUTPUT.PUT_LINE('G3 FAIL: expected -20101');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G3: PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G3 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G4: UPDATE student 1001 SET status = 'Expelled' -> -20101
    BEGIN
        UPDATE students
        SET status = 'Expelled'
        WHERE student_id = 1001;
        DBMS_OUTPUT.PUT_LINE('G4 FAIL: expected -20101');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G4: PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G4 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G5: INSERT enrollment for student 1010, course 103, no date or status
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (
            (SELECT NVL(MAX(enrollment_id), 0) + 1 FROM enrollments),
            1010, v_c103_id
        );
        DBMS_OUTPUT.PUT_LINE('G5: PASS');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G5 FAIL: ' || SQLERRM);
    END;

    -- G6: INSERT enrollment for student 1016, course 110 -> -20109
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (
            (SELECT NVL(MAX(enrollment_id), 0) + 1 FROM enrollments),
            1016, v_c110_id
        );
        DBMS_OUTPUT.PUT_LINE('G6 FAIL: expected -20109');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G6: PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G6 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G7: UPDATE student 1049 SET status = 'Suspended' -> cascade drops Active enrollments
    BEGIN
        UPDATE students
        SET status = 'Suspended'
        WHERE student_id = 1049;
        DBMS_OUTPUT.PUT_LINE('G7: PASS (rows=' || SQL%ROWCOUNT || ')');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G7 FAIL: ' || SQLERRM);
    END;

    -- G8: INSERT enrollment for student 1049, course 105 -> -20102
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (
            (SELECT NVL(MAX(enrollment_id), 0) + 1 FROM enrollments),
            1049, (SELECT course_id FROM courses WHERE course_id = 105)
        );
        DBMS_OUTPUT.PUT_LINE('G8 FAIL: expected -20102');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE('G8: PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G8 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G9: UPDATE course 115 SET max_students = 3
    BEGIN
        UPDATE courses
        SET max_students = 3
        WHERE course_id = v_c115_id;
        DBMS_OUTPUT.PUT_LINE('G9: PASS (rows=' || SQL%ROWCOUNT || ')');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G9 FAIL: ' || SQLERRM);
    END;

    -- G10: INSERT enrollment for student 1020, course 115 -> -20103
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (
            (SELECT NVL(MAX(enrollment_id), 0) + 1 FROM enrollments),
            1020, v_c115_id
        );
        DBMS_OUTPUT.PUT_LINE('G10 FAIL: expected -20103');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('G10: PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G10 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G11: UPDATE course 115 SET max_students = 2 -> -20107
    BEGIN
        UPDATE courses
        SET max_students = 2
        WHERE course_id = v_c115_id;
        DBMS_OUTPUT.PUT_LINE('G11 FAIL: expected -20107');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G11: PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G11 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G12: UPDATE the G5 enrollment SET score = 87.3
    BEGIN
        SELECT enrollment_id
        INTO v_g5_id
        FROM enrollments
        WHERE student_id = 1010
          AND course_id = v_c103_id
          AND ROWNUM = 1;

        UPDATE enrollments
        SET score = 87.3
        WHERE enrollment_id = v_g5_id;
        DBMS_OUTPUT.PUT_LINE('G12: PASS');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G12 FAIL: ' || SQLERRM);
    END;

    -- G13: UPDATE enrollment 5 SET score = 105 -> -20104
    BEGIN
        UPDATE enrollments
        SET score = 105
        WHERE enrollment_id = v_e5_id;
        DBMS_OUTPUT.PUT_LINE('G13 FAIL: expected -20104');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('G13: PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G13 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G14: UPDATE enrollment 5 SET grade = 'A' -> -20105
    BEGIN
        UPDATE enrollments
        SET grade = 'A'
        WHERE enrollment_id = v_e5_id;
        DBMS_OUTPUT.PUT_LINE('G14 FAIL: expected -20105');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                DBMS_OUTPUT.PUT_LINE('G14: PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G14 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G15: DELETE course 101 -> -20106
    BEGIN
        DELETE FROM courses
        WHERE course_id = v_c101_id;
        DBMS_OUTPUT.PUT_LINE('G15 FAIL: expected -20106');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                DBMS_OUTPUT.PUT_LINE('G15: PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G15 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G16: Maintenance mode ON, DELETE enrollment 75, maintenance mode OFF -> -20108
    BEGIN
        trg_support_pkg.set_maintenance_mode(TRUE);
        DELETE FROM enrollments WHERE enrollment_id = v_e75_id;
        DBMS_OUTPUT.PUT_LINE('G16 FAIL: expected -20108');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                DBMS_OUTPUT.PUT_LINE('G16: PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G16 FAIL: ' || SQLERRM);
            END IF;
    END;
    trg_support_pkg.set_maintenance_mode(FALSE);

    -- G17: Audit report & counts by action for this run
    report_pkg.audit_report(v_start_ts);
    FOR r_act IN (
        SELECT action, COUNT(*) AS cnt
        FROM enrollment_audit
        WHERE changed_at >= v_start_ts
        GROUP BY action
        ORDER BY action
    ) LOOP
        DBMS_OUTPUT.PUT_LINE('G17 Action ' || r_act.action || ': ' || r_act.cnt);
    END LOOP;
END;
/

-- G18: Roll back all test changes and verify clean state
ROLLBACK;

SELECT COUNT(*) AS enrollment_cnt FROM enrollments;
SELECT COUNT(*) AS student_cnt FROM students;
SELECT max_students AS course_115_seats FROM courses WHERE course_id = 115;
SELECT COUNT(*) AS audit_cnt FROM enrollment_audit;