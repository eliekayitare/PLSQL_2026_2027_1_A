-- =====================================================================
-- Assignment 6 - Script 06 : Go-Live test (Phase 5.1)
-- Author : Semigabo Irakoze Klevis | ID: 27974
-- Plain SQL only (no registrar_pkg), to prove the rules hold even when
-- someone bypasses the module. One transaction, undone at the end.
-- Run with F5 (Run Script).
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 220
SET PAGESIZE 100

-- highest audit_id before the run: only rows above it belong to this test
VARIABLE g_audit_start NUMBER
EXEC SELECT NVL(MAX(audit_id), 0) INTO :g_audit_start FROM enrollment_audit;

DECLARE
    v_test_start  TIMESTAMP := SYSTIMESTAMP;
    v_code        NUMBER;
    v_errm        VARCHAR2(4000);
    v_rows        NUMBER;
    v_count       NUMBER;
    v_new_id      students.student_id%TYPE;
    v_g5_id       enrollments.enrollment_id%TYPE;
    v_first       students.first_name%TYPE;
    v_last        students.last_name%TYPE;
    v_email       students.email%TYPE;
    v_status      students.status%TYPE;
    v_enr_date    enrollments.enrollment_date%TYPE;
    v_enr_status  enrollments.status%TYPE;
    v_score       enrollments.score%TYPE;
    v_grade       enrollments.grade%TYPE;
    v_ins         NUMBER;
    v_upd         NUMBER;
    v_del         NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('===== GO-LIVE TEST =====');

    -- -----------------------------------------------------------------
    -- G1: re-save every score; the score trigger re-derives the grades
    -- -----------------------------------------------------------------
    BEGIN
        UPDATE enrollments SET score = score WHERE score IS NOT NULL;
        v_rows := SQL%ROWCOUNT;

        SELECT COUNT(*) INTO v_count
        FROM   enrollments
        WHERE  score IS NOT NULL
        AND    NVL(grade, '-') <> CASE
                                      WHEN score >= 90 THEN 'A'
                                      WHEN score >= 80 THEN 'B'
                                      WHEN score >= 70 THEN 'C'
                                      WHEN score >= 60 THEN 'D'
                                      ELSE 'F'
                                  END;

        IF v_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('G1  PASS: ' || v_rows || ' rows updated, grade mismatches now 0');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G1  FAIL: ' || v_rows || ' rows updated, ' || v_count || ' mismatches left');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G1  FAIL: ' || SQLERRM);
    END;

    -- -----------------------------------------------------------------
    -- G2: messy student data is cleaned and status defaults to Active
    -- -----------------------------------------------------------------
    BEGIN
        SELECT MAX(student_id) + 1 INTO v_new_id FROM students;

        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_new_id, ' jane ', ' DOE', 'Jane.Doe@Email.com');

        SELECT first_name, last_name, email, status
        INTO   v_first, v_last, v_email, v_status
        FROM   students
        WHERE  student_id = v_new_id;

        IF v_first = 'Jane' AND v_last = 'Doe' AND v_email = 'jane.doe@email.com'
           AND v_status = reg_constants_pkg.c_student_active THEN
            DBMS_OUTPUT.PUT_LINE('G2  PASS: stored as ' || v_first || ' / ' || v_last
                                 || ' / ' || v_email || ' / ' || v_status);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G2  FAIL: stored as ' || v_first || ' / ' || v_last
                                 || ' / ' || v_email || ' / ' || v_status);
        END IF;
    EXCEPTION
        WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G2  FAIL: ' || SQLERRM);
    END;

    -- -----------------------------------------------------------------
    -- G3: invalid e-mail -> -20101
    -- -----------------------------------------------------------------
    BEGIN
        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_new_id + 1, 'Jane', 'Doe', 'jane.doe-at-email');
        DBMS_OUTPUT.PUT_LINE('G3  FAIL: insert was accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G3  PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G3  FAIL: ' || SQLERRM);
            END IF;
    END;

    -- -----------------------------------------------------------------
    -- G4: invalid status -> -20101
    -- -----------------------------------------------------------------
    BEGIN
        UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
        DBMS_OUTPUT.PUT_LINE('G4  FAIL: update was accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G4  PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G4  FAIL: ' || SQLERRM);
            END IF;
    END;

    -- -----------------------------------------------------------------
    -- G5: enrollment without date or status gets today and Active
    -- -----------------------------------------------------------------
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1010, 103);

        SELECT enrollment_id, enrollment_date, status
        INTO   v_g5_id, v_enr_date, v_enr_status
        FROM   enrollments
        WHERE  student_id = 1010
        AND    course_id  = 103;

        IF TRUNC(v_enr_date) = TRUNC(SYSDATE)
           AND v_enr_status = reg_constants_pkg.c_enrollment_active THEN
            DBMS_OUTPUT.PUT_LINE('G5  PASS: enrollment ' || v_g5_id || ' inserted on '
                                 || TO_CHAR(v_enr_date, 'DD-MON-YYYY') || ', status ' || v_enr_status);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G5  FAIL: date ' || TO_CHAR(v_enr_date, 'DD-MON-YYYY')
                                 || ', status ' || v_enr_status);
        END IF;
    EXCEPTION
        WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G5  FAIL: ' || SQLERRM);
    END;

    -- -----------------------------------------------------------------
    -- G6: 500-level course with a low GPA -> -20109
    -- -----------------------------------------------------------------
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1016, 110);
        DBMS_OUTPUT.PUT_LINE('G6  FAIL: insert was accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G6  PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G6  FAIL: ' || SQLERRM);
            END IF;
    END;

    -- -----------------------------------------------------------------
    -- G7: suspending a student drops his or her Active enrollments
    -- -----------------------------------------------------------------
    BEGIN
        UPDATE students SET status = 'Suspended' WHERE student_id = 1049;

        SELECT COUNT(*) INTO v_count
        FROM   enrollments
        WHERE  student_id = 1049
        AND    status     = reg_constants_pkg.c_enrollment_active;

        SELECT COUNT(*) INTO v_rows
        FROM   enrollment_audit
        WHERE  audit_id  > :g_audit_start
        AND    student_id = 1049
        AND    new_status = trg_support_pkg.c_enr_dropped;

        IF v_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('G7  PASS: ' || v_rows || ' enrollment(s) set to Dropped, '
                                 || 'no Active enrollment left');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G7  FAIL: ' || v_count || ' Active enrollment(s) left');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G7  FAIL: ' || SQLERRM);
    END;

    -- -----------------------------------------------------------------
    -- G8: the suspended student cannot enroll -> -20102
    -- -----------------------------------------------------------------
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1049, 105);
        DBMS_OUTPUT.PUT_LINE('G8  FAIL: insert was accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE('G8  PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G8  FAIL: ' || SQLERRM);
            END IF;
    END;

    -- -----------------------------------------------------------------
    -- G9: capacity down to exactly the Active enrollments -> allowed
    -- -----------------------------------------------------------------
    BEGIN
        UPDATE courses SET max_students = 3 WHERE course_id = 115;
        SELECT COUNT(*) INTO v_count
        FROM   enrollments
        WHERE  course_id = 115 AND status = reg_constants_pkg.c_enrollment_active;
        DBMS_OUTPUT.PUT_LINE('G9  PASS: max_students = 3 allowed (' || v_count
                             || ' Active enrollments)');
    EXCEPTION
        WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G9  FAIL: ' || SQLERRM);
    END;

    -- -----------------------------------------------------------------
    -- G10: one more student in the full course -> -20103, insert undone
    -- -----------------------------------------------------------------
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1020, 115);
        DBMS_OUTPUT.PUT_LINE('G10 FAIL: insert was accepted');
    EXCEPTION
        WHEN OTHERS THEN
            v_code := SQLCODE;
            v_errm := SQLERRM;
            SELECT COUNT(*) INTO v_count
            FROM   enrollments
            WHERE  student_id = 1020 AND course_id = 115;
            IF v_code = trg_support_pkg.c_err_course_full AND v_count = 0 THEN
                DBMS_OUTPUT.PUT_LINE('G10 PASS: ' || v_errm || ' (insert undone)');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G10 FAIL: ' || v_errm || ' (rows left: ' || v_count || ')');
            END IF;
    END;

    -- -----------------------------------------------------------------
    -- G11: capacity below the Active enrollments -> -20107
    -- -----------------------------------------------------------------
    BEGIN
        UPDATE courses SET max_students = 2 WHERE course_id = 115;
        DBMS_OUTPUT.PUT_LINE('G11 FAIL: update was accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G11 PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G11 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- -----------------------------------------------------------------
    -- G12: a score on the G5 enrollment is rounded and graded
    -- -----------------------------------------------------------------
    BEGIN
        SELECT enrollment_id INTO v_g5_id
        FROM   enrollments
        WHERE  student_id = 1010 AND course_id = 103;

        UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_g5_id;

        SELECT score, grade INTO v_score, v_grade
        FROM   enrollments
        WHERE  enrollment_id = v_g5_id;

        IF v_score = 87.5 AND TRIM(v_grade) = 'B' THEN
            DBMS_OUTPUT.PUT_LINE('G12 PASS: enrollment ' || v_g5_id || ' stored as '
                                 || v_score || ', grade ' || v_grade);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G12 FAIL: stored as ' || v_score || ', grade ' || v_grade);
        END IF;
    EXCEPTION
        WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G12 FAIL: ' || SQLERRM);
    END;

    -- -----------------------------------------------------------------
    -- G13: score out of range -> -20104
    -- -----------------------------------------------------------------
    BEGIN
        UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
        DBMS_OUTPUT.PUT_LINE('G13 FAIL: update was accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('G13 PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G13 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- -----------------------------------------------------------------
    -- G14: grade changed without the score -> -20105
    -- -----------------------------------------------------------------
    BEGIN
        UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
        DBMS_OUTPUT.PUT_LINE('G14 FAIL: update was accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                DBMS_OUTPUT.PUT_LINE('G14 PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G14 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- -----------------------------------------------------------------
    -- G15: deleting a course in use -> -20106 (instead of ORA-02292)
    -- -----------------------------------------------------------------
    BEGIN
        DELETE FROM courses WHERE course_id = 101;
        DBMS_OUTPUT.PUT_LINE('G15 FAIL: delete was accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                DBMS_OUTPUT.PUT_LINE('G15 PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G15 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- -----------------------------------------------------------------
    -- G16: maintenance mode blocks the DELETE -> -20108
    -- (switched off again on both paths)
    -- -----------------------------------------------------------------
    BEGIN
        trg_support_pkg.set_maintenance_mode(TRUE);
        DELETE FROM enrollments WHERE enrollment_id = 75;
        trg_support_pkg.set_maintenance_mode(FALSE);
        DBMS_OUTPUT.PUT_LINE('G16 FAIL: delete was accepted');
    EXCEPTION
        WHEN OTHERS THEN
            v_code := SQLCODE;
            v_errm := SQLERRM;
            trg_support_pkg.set_maintenance_mode(FALSE);
            IF v_code = trg_support_pkg.c_err_maintenance_mode THEN
                DBMS_OUTPUT.PUT_LINE('G16 PASS: ' || v_errm);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G16 FAIL: ' || v_errm);
            END IF;
    END;

    -- -----------------------------------------------------------------
    -- Audit report of this run (before the end of the transaction)
    -- -----------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10));
    report_pkg.audit_report(v_test_start);

    -- -----------------------------------------------------------------
    -- G17: audit rows of this run, by action
    -- -----------------------------------------------------------------
    SELECT COUNT(CASE WHEN action = trg_support_pkg.c_audit_insert THEN 1 END),
           COUNT(CASE WHEN action = trg_support_pkg.c_audit_update THEN 1 END),
           COUNT(CASE WHEN action = trg_support_pkg.c_audit_delete THEN 1 END)
    INTO   v_ins, v_upd, v_del
    FROM   enrollment_audit
    WHERE  audit_id > :g_audit_start;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'G17 ' ||
        CASE WHEN v_ins = 1 AND v_upd = 73 AND v_del = 0 THEN 'PASS' ELSE 'CHECK' END
        || ': I = ' || v_ins || ', U = ' || v_upd || ', D = ' || v_del);
END;
/

-- G17 again as a plain query, for the screenshot
SELECT action, COUNT(*) AS audit_rows
FROM   enrollment_audit
WHERE  audit_id > :g_audit_start
GROUP  BY action
ORDER  BY action;

-- ---------------------------------------------------------------------
-- Undo the whole test
-- ---------------------------------------------------------------------
ROLLBACK;

-- ---------------------------------------------------------------------
-- G18: the data is back to its original state
-- ---------------------------------------------------------------------
SELECT (SELECT COUNT(*) FROM enrollments)                          AS enrollments,   -- 75
       (SELECT COUNT(*) FROM students)                             AS students,      -- 50
       (SELECT max_students FROM courses WHERE course_id = 115)    AS seats_115,     -- 35
       (SELECT COUNT(*) FROM enrollment_audit
         WHERE audit_id > :g_audit_start)                          AS test_audit_rows, -- 0
       (SELECT status FROM students WHERE student_id = 1049)       AS status_1049    -- Active
FROM dual;

BEGIN
    DBMS_OUTPUT.PUT_LINE('Maintenance mode after the test: '
        || CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);
END;
/
