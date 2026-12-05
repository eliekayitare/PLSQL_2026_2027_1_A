SET SERVEROUTPUT ON;

-- ===========================================
-- GO-LIVE TEST (Phase 5.1)
-- Purpose : attacks the tables with plain SQL to prove that the triggers enforce R1-R11
-- Rules   : R1 to R11
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- Plain INSERT / UPDATE / DELETE statements only, no registrar_pkg procedures: the rules must
-- hold even when someone bypasses the module. Every test is an inner block. A test that expects
-- an error compares SQLCODE with the matching constant of trg_support_pkg. Everything runs in
-- ONE transaction that ends with ROLLBACK. No ALTER TRIGGER here: it is DDL and would commit.

-- State before the test (the audit table should be empty; the counts are compared after ROLLBACK)
SELECT COUNT(*) AS audit_rows_before  FROM enrollment_audit;
SELECT COUNT(*) AS enrollments_before FROM enrollments;
SELECT COUNT(*) AS students_before    FROM students;
SELECT max_students AS course_115_seats_before FROM courses WHERE course_id = 115;

DECLARE
    v_expected    NUMBER;
    v_rows        NUMBER;
    v_count       NUMBER;
    v_enr_id      enrollments.enrollment_id%TYPE;   -- the enrollment created in G5
    v_first       students.first_name%TYPE;
    v_last        students.last_name%TYPE;
    v_email       students.email%TYPE;
    v_status      students.status%TYPE;
    v_date        enrollments.enrollment_date%TYPE;
    v_enr_status  enrollments.status%TYPE;
    v_score       enrollments.score%TYPE;
    v_grade       enrollments.grade%TYPE;
BEGIN
    -- G1: UPDATE score = score on every graded enrollment repairs every wrong grade
    BEGIN
        SELECT COUNT(*) INTO v_expected FROM enrollments WHERE score IS NOT NULL;

        UPDATE enrollments SET score = score WHERE score IS NOT NULL;
        v_rows := SQL%ROWCOUNT;

        SELECT COUNT(*)
        INTO   v_count
        FROM   enrollments
        WHERE  score IS NOT NULL
        AND    NVL(grade, '?') <> CASE WHEN score >= 90 THEN 'A'
                                       WHEN score >= 80 THEN 'B'
                                       WHEN score >= 70 THEN 'C'
                                       WHEN score >= 60 THEN 'D'
                                       ELSE 'F' END;

        IF v_rows = v_expected AND v_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('G1  | PASS - ' || v_rows || ' rows updated, grade mismatches now ' || v_count);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G1  | FAIL - ' || v_rows || ' rows updated (expected ' || v_expected
                                 || '), grade mismatches now ' || v_count);
        END IF;
    EXCEPTION
        WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G1  | FAIL - ' || SQLERRM);
    END;

    -- G2: names and e-mail are cleaned, the status defaults to Active
    BEGIN
        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (student_seq.NEXTVAL, ' jane ', ' DOE', 'Jane.Doe@Email.com');

        SELECT first_name, last_name, email, status
        INTO   v_first, v_last, v_email, v_status
        FROM   students
        WHERE  email = 'jane.doe@email.com';

        IF v_first = 'Jane' AND v_last = 'Doe' AND v_email = 'jane.doe@email.com' AND v_status = 'Active' THEN
            DBMS_OUTPUT.PUT_LINE('G2  | PASS - stored as ' || v_first || ' / ' || v_last || ' / ' || v_email || ' / ' || v_status);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G2  | FAIL - stored as ' || v_first || ' / ' || v_last || ' / ' || v_email || ' / ' || v_status);
        END IF;
    EXCEPTION
        WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G2  | FAIL - ' || SQLERRM);
    END;

    -- G3: an e-mail without @ is rejected
    BEGIN
        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (student_seq.NEXTVAL, 'Jane', 'Doe', 'jane.doe-at-email');
        DBMS_OUTPUT.PUT_LINE('G3  | FAIL - the insert was accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G3  | PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G3  | FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G4: an invalid status is rejected
    BEGIN
        UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
        DBMS_OUTPUT.PUT_LINE('G4  | FAIL - the update was accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G4  | PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G4  | FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G5: an enrollment without date and status gets today's date and 'Active'
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1010, 103)
        RETURNING enrollment_id INTO v_enr_id;

        SELECT enrollment_date, status
        INTO   v_date, v_enr_status
        FROM   enrollments
        WHERE  enrollment_id = v_enr_id;

        IF TRUNC(v_date) = TRUNC(SYSDATE) AND v_enr_status = 'Active' THEN
            DBMS_OUTPUT.PUT_LINE('G5  | PASS - enrollment ' || v_enr_id || ' on ' || TO_CHAR(v_date, 'DD-MON-YYYY')
                                 || ' with status ' || v_enr_status);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G5  | FAIL - date ' || TO_CHAR(v_date, 'DD-MON-YYYY') || ', status ' || v_enr_status);
        END IF;
    EXCEPTION
        WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G5  | FAIL - ' || SQLERRM);
    END;

    -- G6: a 500-level course needs a GPA of at least 3.0
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1016, 110);
        DBMS_OUTPUT.PUT_LINE('G6  | FAIL - the insert was accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G6  | PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G6  | FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G7: suspending a student drops the student's Active enrollments (the trigger prints a line)
    BEGIN
        SELECT COUNT(*) INTO v_expected FROM enrollments WHERE student_id = 1049 AND status = 'Active';

        UPDATE students SET status = 'Suspended' WHERE student_id = 1049;

        SELECT COUNT(*) INTO v_count FROM enrollments WHERE student_id = 1049 AND status = 'Dropped';
        SELECT COUNT(*) INTO v_rows  FROM enrollments WHERE student_id = 1049 AND status = 'Active';

        IF v_count = v_expected AND v_rows = 0 THEN
            DBMS_OUTPUT.PUT_LINE('G7  | PASS - ' || v_count || ' enrollment(s) set to Dropped');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G7  | FAIL - dropped ' || v_count || ', still active ' || v_rows);
        END IF;
    EXCEPTION
        WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G7  | FAIL - ' || SQLERRM);
    END;

    -- G8: a student who is not Active cannot be enrolled
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1049, 105);
        DBMS_OUTPUT.PUT_LINE('G8  | FAIL - the insert was accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE('G8  | PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G8  | FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G9: the capacity of course 115 can be lowered to its 3 Active enrollments
    BEGIN
        UPDATE courses SET max_students = 3 WHERE course_id = 115;
        IF SQL%ROWCOUNT = 1 THEN
            DBMS_OUTPUT.PUT_LINE('G9  | PASS - max_students of course 115 is now 3');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G9  | FAIL - no row updated');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G9  | FAIL - ' || SQLERRM);
    END;

    -- G10: the 4th Active enrollment in course 115 is refused and the INSERT is undone
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1020, 115);
        DBMS_OUTPUT.PUT_LINE('G10 | FAIL - the insert was accepted');
    EXCEPTION
        WHEN OTHERS THEN
            SELECT COUNT(*) INTO v_count FROM enrollments WHERE student_id = 1020 AND course_id = 115;
            IF SQLCODE = trg_support_pkg.c_err_course_full AND v_count = 0 THEN
                DBMS_OUTPUT.PUT_LINE('G10 | PASS - ' || SQLERRM || ' (rows left for 1020 in 115: ' || v_count || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G10 | FAIL - ' || SQLERRM || ' (rows left: ' || v_count || ')');
            END IF;
    END;

    -- G11: the capacity cannot go below the current Active enrollments
    BEGIN
        UPDATE courses SET max_students = 2 WHERE course_id = 115;
        DBMS_OUTPUT.PUT_LINE('G11 | FAIL - the update was accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G11 | PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G11 | FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G12: a score is rounded to 0.5 and the grade follows (uses the enrollment created in G5)
    BEGIN
        IF v_enr_id IS NULL THEN
            DBMS_OUTPUT.PUT_LINE('G12 | FAIL - G5 did not create an enrollment');
        ELSE
            UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_enr_id;

            SELECT score, grade INTO v_score, v_grade FROM enrollments WHERE enrollment_id = v_enr_id;

            IF v_score = 87.5 AND v_grade = 'B' THEN
                DBMS_OUTPUT.PUT_LINE('G12 | PASS - stored as ' || v_score || ' (' || v_grade || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G12 | FAIL - stored as ' || v_score || ' (' || v_grade || ')');
            END IF;
        END IF;
    EXCEPTION
        WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G12 | FAIL - ' || SQLERRM);
    END;

    -- G13: a score above 100 is rejected
    BEGIN
        UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
        DBMS_OUTPUT.PUT_LINE('G13 | FAIL - the update was accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('G13 | PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G13 | FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G14: a grade cannot be changed on its own
    BEGIN
        UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
        DBMS_OUTPUT.PUT_LINE('G14 | FAIL - the update was accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                DBMS_OUTPUT.PUT_LINE('G14 | PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G14 | FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G15: a course that still has enrollments cannot be deleted
    BEGIN
        DELETE FROM courses WHERE course_id = 101;
        DBMS_OUTPUT.PUT_LINE('G15 | FAIL - the delete was accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                DBMS_OUTPUT.PUT_LINE('G15 | PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G15 | FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G16: in maintenance mode no change to ENROLLMENTS is allowed; the mode is switched off again
    trg_support_pkg.set_maintenance_mode(TRUE);
    BEGIN
        DELETE FROM enrollments WHERE enrollment_id = 75;
        DBMS_OUTPUT.PUT_LINE('G16 | FAIL - the delete was accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                DBMS_OUTPUT.PUT_LINE('G16 | PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G16 | FAIL - ' || SQLERRM);
            END IF;
    END;
    trg_support_pkg.set_maintenance_mode(FALSE);

EXCEPTION
    WHEN OTHERS THEN
        trg_support_pkg.set_maintenance_mode(FALSE);
        DBMS_OUTPUT.PUT_LINE('TEST ABORTED: ' || SQLERRM);
END;
/

-- G17: audit rows of this run by action (D is shown with 0 when there is no delete)
SELECT a.action, COUNT(x.audit_id) AS audit_rows
FROM  (SELECT 'I' AS action FROM dual
       UNION ALL SELECT 'U' FROM dual
       UNION ALL SELECT 'D' FROM dual) a
LEFT JOIN enrollment_audit x ON x.action = a.action
GROUP BY a.action
ORDER BY a.action;

-- The audit report, printed before the ROLLBACK (it lists every change made by this run)
BEGIN
    report_pkg.audit_report;
END;
/

-- Undo the whole test
ROLLBACK;

-- G18: proof that the data is back to its original state
SELECT COUNT(*) AS enrollments_after FROM enrollments;
SELECT COUNT(*) AS students_after    FROM students;
SELECT max_students AS course_115_seats_after FROM courses WHERE course_id = 115;
SELECT COUNT(*) AS audit_rows_after  FROM enrollment_audit;
SELECT student_id, status FROM students WHERE student_id = 1049;
SELECT COUNT(*) AS students_named_doe FROM students WHERE last_name = 'Doe';
