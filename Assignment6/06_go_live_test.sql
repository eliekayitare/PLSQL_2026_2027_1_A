-- =====================================================================
-- FILE    : 06_go_live_test.sql                  (Phase 5.1)
-- Purpose : attack the tables with PLAIN SQL (no registrar_pkg) and prove
--           that the triggers enforce R1-R11. One transaction, ROLLBACK
--           at the end, then SQL proof that the data is unchanged.
-- Author  : MUTAMU KEZA Belinda | ID: 28774
-- Run as  : Run Script (F5) in SQL Developer
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- state before the test (used by G17 / G18)
VARIABLE v_max_audit    NUMBER
VARIABLE v_enrollments  NUMBER
VARIABLE v_students     NUMBER
VARIABLE v_seats_115    NUMBER

BEGIN
    SELECT NVL(MAX(audit_id), 0) INTO :v_max_audit   FROM enrollment_audit;
    SELECT COUNT(*)              INTO :v_enrollments FROM enrollments;
    SELECT COUNT(*)              INTO :v_students    FROM students;
    SELECT max_students          INTO :v_seats_115   FROM courses WHERE course_id = 115;
    DBMS_OUTPUT.PUT_LINE('Before test: ' || :v_enrollments || ' enrollments, '
        || :v_students || ' students, course 115 has ' || :v_seats_115
        || ' seats, highest audit_id = ' || :v_max_audit);
END;
/

DECLARE
    v_start      TIMESTAMP := SYSTIMESTAMP;
    v_rows       PLS_INTEGER;
    v_count      PLS_INTEGER;
    v_graded     PLS_INTEGER;
    v_new_sid    students.student_id%TYPE;
    v_first      students.first_name%TYPE;
    v_last       students.last_name%TYPE;
    v_email      students.email%TYPE;
    v_status     students.status%TYPE;
    v_g5_id      enrollments.enrollment_id%TYPE;
    v_date       enrollments.enrollment_date%TYPE;
    v_score      enrollments.score%TYPE;
    v_grade      enrollments.grade%TYPE;
    v_seats      courses.max_students%TYPE;
    v_i          PLS_INTEGER;
    v_u          PLS_INTEGER;
    v_d          PLS_INTEGER;

    -- prints one row of the Go-Live table
    PROCEDURE result(p_test IN VARCHAR2, p_ok IN BOOLEAN, p_detail IN VARCHAR2) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(RPAD(p_test, 4) || CASE WHEN p_ok THEN 'PASS ' ELSE 'FAIL ' END
                             || '| ' || p_detail);
    END result;

    -- number of graded enrollments whose grade does not match R5
    FUNCTION grade_mismatches RETURN PLS_INTEGER IS
        n PLS_INTEGER;
    BEGIN
        SELECT COUNT(*) INTO n
        FROM   enrollments e
        WHERE  e.score IS NOT NULL
        AND    NVL(e.grade, '-') <> NVL(reg_util_pkg.letter_grade(e.score), '-');
        RETURN n;
    END grade_mismatches;
BEGIN
    DBMS_OUTPUT.PUT_LINE(RPAD('=', 78, '='));
    DBMS_OUTPUT.PUT_LINE('GO-LIVE TEST - plain SQL against the triggers');
    DBMS_OUTPUT.PUT_LINE(RPAD('=', 78, '='));

    -- G1: touching every score re-derives every grade (R5)
    BEGIN
        SELECT COUNT(*) INTO v_graded FROM enrollments WHERE score IS NOT NULL;
        DBMS_OUTPUT.PUT_LINE('G1  grade mismatches before: ' || grade_mismatches);
        UPDATE enrollments SET score = score WHERE score IS NOT NULL;
        v_rows  := SQL%ROWCOUNT;
        v_count := grade_mismatches;
        result('G1', v_rows = v_graded AND v_count = 0,
               v_rows || ' rows updated; grade mismatches now ' || v_count);
    EXCEPTION
        WHEN OTHERS THEN result('G1', FALSE, SQLERRM);
    END;

    -- G2: names and e-mail cleaned, status defaulted (R1)
    BEGIN
        SELECT NVL(MAX(student_id), 0) + 1 INTO v_new_sid FROM students;
        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_new_sid, ' jane ', ' DOE', 'Jane.Doe@Email.com');
        SELECT first_name, last_name, email, status
        INTO   v_first, v_last, v_email, v_status
        FROM   students WHERE student_id = v_new_sid;
        result('G2', v_first = 'Jane' AND v_last = 'Doe'
                     AND v_email = 'jane.doe@email.com' AND v_status = 'Active',
               'Stored as ' || v_first || ' / ' || v_last || ' / ' || v_email
               || ' / ' || v_status || ' (student ' || v_new_sid || ')');
    EXCEPTION
        WHEN OTHERS THEN result('G2', FALSE, SQLERRM);
    END;

    -- G3: invalid e-mail (R1)
    BEGIN
        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_new_sid + 1, 'Jane', 'Doe', 'jane.doe-at-email');
        result('G3', FALSE, 'no error - student was inserted');
    EXCEPTION
        WHEN OTHERS THEN
            result('G3', SQLCODE = trg_support_pkg.c_err_invalid_student, SQLERRM);
    END;

    -- G4: invalid status (R1)
    BEGIN
        UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
        result('G4', FALSE, 'no error - status was changed');
    EXCEPTION
        WHEN OTHERS THEN
            result('G4', SQLCODE = trg_support_pkg.c_err_invalid_student, SQLERRM);
    END;

    -- G5: defaults for a new enrollment (R2)
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1010, 103);
        SELECT enrollment_id, enrollment_date, status
        INTO   v_g5_id, v_date, v_status
        FROM   enrollments
        WHERE  student_id = 1010 AND course_id = 103;
        result('G5', TRUNC(v_date) = TRUNC(SYSDATE) AND v_status = 'Active',
               'Inserted enrollment ' || v_g5_id || ' with date '
               || TO_CHAR(v_date, 'YYYY-MM-DD') || ' and status ' || v_status);
    EXCEPTION
        WHEN OTHERS THEN result('G5', FALSE, SQLERRM);
    END;

    -- G6: 500-level course with GPA below 3.0 (R11)
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1016, 110);
        result('G6', FALSE, 'no error - enrollment was inserted');
    EXCEPTION
        WHEN OTHERS THEN
            result('G6', SQLCODE = trg_support_pkg.c_err_gpa_too_low, SQLERRM);
    END;

    -- G7: student leaves Active -> enrollments Dropped (R8)
    BEGIN
        UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
        SELECT COUNT(*) INTO v_count
        FROM   enrollments
        WHERE  student_id = 1049 AND status = 'Dropped';
        result('G7', v_count = 1, v_count || ' enrollment(s) of student 1049 now Dropped');
    EXCEPTION
        WHEN OTHERS THEN result('G7', FALSE, SQLERRM);
    END;

    -- G8: student not active (R3)
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1049, 105);
        result('G8', FALSE, 'no error - enrollment was inserted');
    EXCEPTION
        WHEN OTHERS THEN
            result('G8', SQLCODE = trg_support_pkg.c_err_student_not_active, SQLERRM);
    END;

    -- G9: lower ENG101 to exactly its Active enrollments (R9 allows it)
    BEGIN
        SELECT COUNT(*) INTO v_count
        FROM   enrollments WHERE course_id = 115 AND status = 'Active';
        UPDATE courses SET max_students = 3 WHERE course_id = 115;
        SELECT max_students INTO v_seats FROM courses WHERE course_id = 115;
        result('G9', v_seats = 3,
               'Allowed: max_students = ' || v_seats || ' (' || v_count || ' Active enrollments)');
    EXCEPTION
        WHEN OTHERS THEN result('G9', FALSE, SQLERRM);
    END;

    -- G10: course full (R4, statement-level trigger)
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1020, 115);
        result('G10', FALSE, 'no error - enrollment was inserted');
    EXCEPTION
        WHEN OTHERS THEN
            SELECT COUNT(*) INTO v_count
            FROM   enrollments WHERE student_id = 1020 AND course_id = 115;
            result('G10', SQLCODE = trg_support_pkg.c_err_course_full AND v_count = 0,
                   SQLERRM || ' [rows for 1020/115 after: ' || v_count || ']');
    END;

    -- G11: capacity below current Active enrollments (R9)
    BEGIN
        UPDATE courses SET max_students = 2 WHERE course_id = 115;
        result('G11', FALSE, 'no error - max_students was changed');
    EXCEPTION
        WHEN OTHERS THEN
            result('G11', SQLCODE = trg_support_pkg.c_err_capacity_too_low, SQLERRM);
    END;

    -- G12: score rounded, grade derived (R5)
    BEGIN
        UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_g5_id;
        SELECT score, grade INTO v_score, v_grade
        FROM   enrollments WHERE enrollment_id = v_g5_id;
        result('G12', v_score = 87.5 AND v_grade = 'B',
               'Stored as ' || TO_CHAR(v_score, 'FM990.0') || ', grade ' || v_grade
               || ' (enrollment ' || v_g5_id || ')');
    EXCEPTION
        WHEN OTHERS THEN result('G12', FALSE, SQLERRM);
    END;

    -- G13: score out of range (R5)
    BEGIN
        UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
        result('G13', FALSE, 'no error - score was changed');
    EXCEPTION
        WHEN OTHERS THEN
            result('G13', SQLCODE = trg_support_pkg.c_err_invalid_score, SQLERRM);
    END;

    -- G14: grade changed on its own (R6)
    BEGIN
        UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
        result('G14', FALSE, 'no error - grade was changed');
    EXCEPTION
        WHEN OTHERS THEN
            result('G14', SQLCODE = trg_support_pkg.c_err_grade_change, SQLERRM);
    END;

    -- G15: course still in use (R9)
    BEGIN
        DELETE FROM courses WHERE course_id = 101;
        result('G15', FALSE, 'no error - course was deleted');
    EXCEPTION
        WHEN OTHERS THEN
            result('G15', SQLCODE = trg_support_pkg.c_err_course_in_use, SQLERRM);
    END;

    -- G16: maintenance mode (R10)
    BEGIN
        trg_support_pkg.set_maintenance_mode(TRUE);
        DELETE FROM enrollments WHERE enrollment_id = 75;
        trg_support_pkg.set_maintenance_mode(FALSE);
        result('G16', FALSE, 'no error - enrollment was deleted');
    EXCEPTION
        WHEN OTHERS THEN
            trg_support_pkg.set_maintenance_mode(FALSE);
            result('G16', SQLCODE = trg_support_pkg.c_err_maintenance_mode,
                   SQLERRM || ' [maintenance mode now '
                   || CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END || ']');
    END;

    -- G17: audit rows of this run (R7)
    BEGIN
        SELECT NVL(SUM(CASE action WHEN 'I' THEN 1 ELSE 0 END), 0),
               NVL(SUM(CASE action WHEN 'U' THEN 1 ELSE 0 END), 0),
               NVL(SUM(CASE action WHEN 'D' THEN 1 ELSE 0 END), 0)
        INTO   v_i, v_u, v_d
        FROM   enrollment_audit
        WHERE  audit_id > :v_max_audit;
        result('G17', v_i = 1 AND v_u = v_graded + 2 AND v_d = 0,
               'I = ' || v_i || ', U = ' || v_u || ', D = ' || v_d);
    EXCEPTION
        WHEN OTHERS THEN result('G17', FALSE, SQLERRM);
    END;

    DBMS_OUTPUT.PUT_LINE(RPAD('=', 78, '='));

    -- audit report of this run, before the end of the transaction
    report_pkg.audit_report(v_start);
END;
/

-- ---------------------------------------------------------------------
-- End of the transaction
-- ---------------------------------------------------------------------
ROLLBACK;

-- ---------------------------------------------------------------------
-- G18: everything is back to the original state
-- ---------------------------------------------------------------------
SELECT (SELECT COUNT(*) FROM enrollments)                        AS enrollments,
       (SELECT COUNT(*) FROM students)                           AS students,
       (SELECT max_students FROM courses WHERE course_id = 115)  AS course_115_seats,
       (SELECT COUNT(*) FROM enrollment_audit
        WHERE  audit_id > :v_max_audit)                          AS audit_rows_from_test,
       CASE WHEN (SELECT COUNT(*) FROM enrollments) = :v_enrollments
             AND (SELECT COUNT(*) FROM students)    = :v_students
             AND (SELECT max_students FROM courses WHERE course_id = 115) = :v_seats_115
             AND (SELECT COUNT(*) FROM enrollment_audit WHERE audit_id > :v_max_audit) = 0
            THEN 'PASS' ELSE 'CHECK' END                          AS g18
FROM   dual;

SELECT student_id, status FROM students WHERE student_id IN (1001, 1049);
