-- ===========================================
-- FILE    : 06_go_live_test.sql
-- Phase 5 : Go-Live Integration Test
-- Student : Melissa | ID: 28478
-- ===========================================
-- Uses plain SQL (INSERT/UPDATE/DELETE) to
-- prove triggers enforce rules even when
-- someone bypasses registrar_pkg.
-- Each test is in its own inner block.
-- A test expecting an error compares SQLCODE
-- with the matching constant from
-- trg_support_pkg and prints PASS or FAIL.
-- Ends with ROLLBACK and verifies data is back.
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
    v_start_ts   TIMESTAMP := SYSTIMESTAMP;
    v_enr_id     enrollments.enrollment_id%TYPE;
    v_enr_count  NUMBER;
    v_audit_count NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('  GO-LIVE TEST');
    DBMS_OUTPUT.PUT_LINE('  Assignment 6 - Trigger Validation');
    DBMS_OUTPUT.PUT_LINE('========================================');

    -- ── G1: Valid INSERT into ENROLLMENTS ────────
    -- Expected: succeeds; trg_enrollments_before_insert
    -- fills defaults and audit trigger fires
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('G1: Valid enrollment INSERT');
    BEGIN
        INSERT INTO enrollments
            (enrollment_id, student_id, course_id, status)
        VALUES
            (enrollment_seq.NEXTVAL, 1010, 103, 'Active');
        DBMS_OUTPUT.PUT_LINE('PASS: row inserted');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
    END;

    -- ── G2: INSERT - suspended student (R1) ──────
    -- Expected: rejected with c_err_student_not_active
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('G2: Enroll suspended student (expect -20102)');
    BEGIN
        UPDATE students SET status = 'Suspended'
         WHERE student_id = 1049;

        INSERT INTO enrollments
            (enrollment_id, student_id, course_id, status)
        VALUES
            (enrollment_seq.NEXTVAL, 1049, 101, 'Active');
        DBMS_OUTPUT.PUT_LINE('FAIL: should have been rejected');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE('PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL unexpected: ' || SQLERRM);
            END IF;
    END;

    -- ── G3: INSERT - 500-level, GPA too low (R4) ──
    -- Expected: rejected with c_err_gpa_too_low
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('G3: Enroll low-GPA student in 500-level (expect -20109)');
    BEGIN
        -- student 1016 has low GPA, course 110 is CS501 (500-level)
        INSERT INTO enrollments
            (enrollment_id, student_id, course_id, status)
        VALUES
            (enrollment_seq.NEXTVAL, 1016, 110, 'Active');
        DBMS_OUTPUT.PUT_LINE('FAIL: should have been rejected');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL unexpected: ' || SQLERRM);
            END IF;
    END;

    -- ── G4: Score out of range (R5) ───────────────
    -- Expected: rejected with c_err_invalid_score
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('G4: Score 105 (expect -20104)');
    BEGIN
        UPDATE enrollments SET score = 105
         WHERE enrollment_id = 76;
        DBMS_OUTPUT.PUT_LINE('FAIL: should have been rejected');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL unexpected: ' || SQLERRM);
            END IF;
    END;

    -- ── G5: Valid score, grade auto-set (R5, R6) ──
    -- Expected: succeeds; score rounded, grade computed
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('G5: Valid score 87.3 (expect round to 87.5, grade B)');
    BEGIN
        -- Use the new enrollment from G1
        SELECT enrollment_id INTO v_enr_id
          FROM enrollments
         WHERE student_id = 1010
           AND course_id  = 103
           AND enrollment_date >= TRUNC(SYSDATE);

        UPDATE enrollments SET score = 87.3
         WHERE enrollment_id = v_enr_id;

        DECLARE
            v_score enrollments.score%TYPE;
            v_grade enrollments.grade%TYPE;
        BEGIN
            SELECT score, grade INTO v_score, v_grade
              FROM enrollments WHERE enrollment_id = v_enr_id;
            IF v_score = 87.5 AND v_grade = 'B' THEN
                DBMS_OUTPUT.PUT_LINE('PASS: score=' || v_score
                    || ' grade=' || v_grade);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL: score=' || v_score
                    || ' grade=' || v_grade);
            END IF;
        END;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
    END;

    -- ── G6: Grade change without score (R6) ───────
    -- Expected: rejected with c_err_grade_change
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('G6: Grade change without score (expect -20105)');
    BEGIN
        UPDATE enrollments SET grade = 'A'
         WHERE enrollment_id = 76;
        DBMS_OUTPUT.PUT_LINE('FAIL: should have been rejected');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                DBMS_OUTPUT.PUT_LINE('PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL unexpected: ' || SQLERRM);
            END IF;
    END;

    -- ── G7: Delete course with enrollments (R8) ───
    -- Expected: rejected with c_err_course_in_use
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('G7: Delete course with enrollments (expect -20106)');
    BEGIN
        DELETE FROM courses WHERE course_id = 101;
        DBMS_OUTPUT.PUT_LINE('FAIL: should have been rejected');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                DBMS_OUTPUT.PUT_LINE('PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL unexpected: ' || SQLERRM);
            END IF;
    END;

    -- ── G8: Capacity below active enrollments (R9) ─
    -- Expected: rejected with c_err_capacity_too_low
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('G8: Set max_students below enrolled (expect -20107)');
    BEGIN
        UPDATE courses SET max_students = 1
         WHERE course_id = 101;
        DBMS_OUTPUT.PUT_LINE('FAIL: should have been rejected');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE('PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL unexpected: ' || SQLERRM);
            END IF;
    END;

    -- ── G9: Student name normalisation (R11) ──────
    -- Expected: INITCAP applied automatically
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('G9: Name normalised to INITCAP');
    BEGIN
        UPDATE students
           SET first_name = 'alice', last_name = 'johnson'
         WHERE student_id = 1001;

        DECLARE
            v_fn students.first_name%TYPE;
            v_ln students.last_name%TYPE;
        BEGIN
            SELECT first_name, last_name INTO v_fn, v_ln
              FROM students WHERE student_id = 1001;
            IF v_fn = 'Alice' AND v_ln = 'Johnson' THEN
                DBMS_OUTPUT.PUT_LINE('PASS: ' || v_fn || ' ' || v_ln);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL: ' || v_fn || ' ' || v_ln);
            END IF;
        END;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
    END;

    -- ── G10: Email normalised to lower case (R11) ──
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('G10: Email normalised to lower case');
    BEGIN
        UPDATE students
           SET email = 'ALICE@AUCA.AC.RW'
         WHERE student_id = 1001;

        DECLARE
            v_email students.email%TYPE;
        BEGIN
            SELECT email INTO v_email
              FROM students WHERE student_id = 1001;
            IF v_email = LOWER(v_email) THEN
                DBMS_OUTPUT.PUT_LINE('PASS: ' || v_email);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL: ' || v_email);
            END IF;
        END;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
    END;

    -- ── G11: Bad email rejected (R11) ─────────────
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('G11: Bad email rejected (expect -20101)');
    BEGIN
        UPDATE students SET email = 'bademail'
         WHERE student_id = 1001;
        DBMS_OUTPUT.PUT_LINE('FAIL: should have been rejected');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL unexpected: ' || SQLERRM);
            END IF;
    END;

    -- ── G12: Cascade drop on student suspend (R7) ──
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('G12: Suspend student cascades to Dropped enrollments');
    BEGIN
        DECLARE
            v_before NUMBER;
            v_after  NUMBER;
        BEGIN
            SELECT COUNT(*) INTO v_before
              FROM enrollments
             WHERE student_id = 1001 AND status = 'Active';

            UPDATE students SET status = 'Suspended'
             WHERE student_id = 1001;

            SELECT COUNT(*) INTO v_after
              FROM enrollments
             WHERE student_id = 1001 AND status = 'Active';

            IF v_after = 0 AND v_before > 0 THEN
                DBMS_OUTPUT.PUT_LINE('PASS: ' || v_before
                    || ' Active -> 0 Active after suspend');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL: before=' || v_before
                    || ' after=' || v_after);
            END IF;
        END;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
    END;

    -- ── G13: Maintenance mode blocks DML (R10) ────
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('G13: Maintenance mode blocks INSERT (expect -20108)');
    BEGIN
        trg_support_pkg.set_maintenance_mode(TRUE);
        BEGIN
            INSERT INTO enrollments
                (enrollment_id, student_id, course_id, status)
            VALUES
                (enrollment_seq.NEXTVAL, 1002, 102, 'Active');
            DBMS_OUTPUT.PUT_LINE('FAIL: should have been blocked');
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                    DBMS_OUTPUT.PUT_LINE('PASS: ' || SQLERRM);
                ELSE
                    DBMS_OUTPUT.PUT_LINE('FAIL unexpected: ' || SQLERRM);
                END IF;
        END;
        trg_support_pkg.set_maintenance_mode(FALSE);
    END;

    -- ── G14: Audit report before rollback ─────────
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('G14: Audit report for this test run');
    report_pkg.audit_report(v_start_ts);

    -- ── G15: Overcapacity blocked (R3) ────────────
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('G15: Overcapacity blocked (expect -20103)');
    BEGIN
        UPDATE courses SET max_students = 3
         WHERE course_id = 115;

        -- Fill course 115 to capacity
        INSERT INTO enrollments
            (enrollment_id, student_id, course_id, status)
        VALUES (enrollment_seq.NEXTVAL, 1020, 115, 'Active');
        INSERT INTO enrollments
            (enrollment_id, student_id, course_id, status)
        VALUES (enrollment_seq.NEXTVAL, 1021, 115, 'Active');
        INSERT INTO enrollments
            (enrollment_id, student_id, course_id, status)
        VALUES (enrollment_seq.NEXTVAL, 1022, 115, 'Active');

        -- This one should exceed capacity
        BEGIN
            INSERT INTO enrollments
                (enrollment_id, student_id, course_id, status)
            VALUES (enrollment_seq.NEXTVAL, 1023, 115, 'Active');
            DBMS_OUTPUT.PUT_LINE('FAIL: should have been rejected');
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                    DBMS_OUTPUT.PUT_LINE('PASS: ' || SQLERRM);
                ELSE
                    DBMS_OUTPUT.PUT_LINE('FAIL unexpected: ' || SQLERRM);
                END IF;
        END;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('FAIL outer: ' || SQLERRM);
    END;

    -- ── G16: Score 91.2 auto-rounded to 91 ────────
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('G16: Score 91.2 rounded to 91 and grade A');
    BEGIN
        UPDATE enrollments SET score = 91.2
         WHERE enrollment_id = 76;

        DECLARE
            v_score enrollments.score%TYPE;
            v_grade enrollments.grade%TYPE;
        BEGIN
            SELECT score, grade INTO v_score, v_grade
              FROM enrollments WHERE enrollment_id = 76;
            IF v_score = 91 AND v_grade = 'A' THEN
                DBMS_OUTPUT.PUT_LINE('PASS: score=' || v_score
                    || ' grade=' || v_grade);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL: score=' || v_score
                    || ' grade=' || v_grade);
            END IF;
        END;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
    END;

    -- ── ROLLBACK ──────────────────────────────────
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('--- ROLLBACK ---');
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Transaction rolled back.');

    -- ── Verify data is restored ───────────────────
    SELECT COUNT(*) INTO v_enr_count FROM enrollments;
    SELECT COUNT(*) INTO v_audit_count
      FROM enrollment_audit
     WHERE changed_at >= v_start_ts;

    DBMS_OUTPUT.PUT_LINE('Enrollments after rollback : ' || v_enr_count);
    DBMS_OUTPUT.PUT_LINE('Audit rows from this test  : ' || v_audit_count);

    IF v_enr_count = 75 THEN
        DBMS_OUTPUT.PUT_LINE('PASS: enrollments back to 75');
    ELSE
        DBMS_OUTPUT.PUT_LINE('FAIL: expected 75 enrollments, got ' || v_enr_count);
    END IF;

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('  GO-LIVE TEST COMPLETE');
    DBMS_OUTPUT.PUT_LINE('========================================');
END;
/
