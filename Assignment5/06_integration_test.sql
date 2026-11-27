-- ===========================================
-- FILE    : 06_integration_test.sql
-- Phase 5 : Integration Test
-- Student : Melissa | ID: 28478
-- ===========================================
-- Runs all tests in a single transaction and
-- ends with ROLLBACK so it can be re-run.
-- Every enrollment ID needed is found with SQL.
-- ===========================================

SET SERVEROUTPUT ON

-- Capture starting log count so we only count
-- rows written during this test run
DECLARE
    v_start_log_id  NUMBER;
    v_msg           VARCHAR2(200);
    v_old_gpa       NUMBER;
    v_new_gpa       NUMBER;
    v_enr_id        enrollments.enrollment_id%TYPE;
BEGIN
    SELECT NVL(MAX(log_id), 0) INTO v_start_log_id FROM registrar_log;

    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('  ASSIGNMENT 5 INTEGRATION TEST');
    DBMS_OUTPUT.PUT_LINE('========================================');

    -- ── Step 1: Test conditions ──────────────────
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('--- Step 1: Test Conditions ---');
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses  SET max_students = 3     WHERE course_id  = 115;
    DBMS_OUTPUT.PUT_LINE('Student 1049 set to Suspended');
    DBMS_OUTPUT.PUT_LINE('Course 115 max_students set to 3');

    -- ── Step 2: Enrollment requests ──────────────
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('--- Step 2: Enrollment Requests ---');

    -- T1: Enroll 1010 in 103 → Enrolled
    registrar_pkg.enroll_student(1010, 103, v_msg);
    DBMS_OUTPUT.PUT_LINE('T1: ' || v_msg);

    -- T2: Enroll 1001 in 101 → Rejected ALREADY ENROLLED
    registrar_pkg.enroll_student(1001, 101, v_msg);
    DBMS_OUTPUT.PUT_LINE('T2: ' || v_msg);

    -- T3: Enroll 1016 in 110 → Rejected GPA TOO LOW
    registrar_pkg.enroll_student(1016, 110, v_msg);
    DBMS_OUTPUT.PUT_LINE('T3: ' || v_msg);

    -- T4: Enroll 1049 in 104 → Rejected STUDENT NOT ACTIVE
    registrar_pkg.enroll_student(1049, 104, v_msg);
    DBMS_OUTPUT.PUT_LINE('T4: ' || v_msg);

    -- T5: Enroll 1020 in 115 → Rejected COURSE FULL
    registrar_pkg.enroll_student(1020, 115, v_msg);
    DBMS_OUTPUT.PUT_LINE('T5: ' || v_msg);

    -- T6: Enroll 9999 in 101 → Rejected STUDENT NOT FOUND
    registrar_pkg.enroll_student(9999, 101, v_msg);
    DBMS_OUTPUT.PUT_LINE('T6: ' || v_msg);

    -- T7: Enroll 1030 in course code 'CS999' → Rejected COURSE NOT FOUND
    registrar_pkg.enroll_student(1030, 'CS999', v_msg);
    DBMS_OUTPUT.PUT_LINE('T7: ' || v_msg);

    -- ── Step 3: Scores ───────────────────────────
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('--- Step 3: Record Scores ---');

    -- T8: Score 87.3 for the enrollment just created (1010 in 103)
    -- Find enrollment_id with SQL - do not type it
    SELECT enrollment_id INTO v_enr_id
      FROM enrollments
     WHERE student_id = 1010
       AND course_id  = 103
       AND status     = 'Active'
       AND enrollment_date >= TRUNC(SYSDATE);

    registrar_pkg.record_score(v_enr_id, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE('T8: ' || v_msg);

    -- T9: Score 91.2 for enrollment 76 (first real enrollment)
    registrar_pkg.record_score(76, 91.2, v_msg);
    DBMS_OUTPUT.PUT_LINE('T9: ' || v_msg);

    -- T10: Score 105 → Rejected out of range
    registrar_pkg.record_score(76, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE('T10: ' || v_msg);

    -- T11: Score 80 for enrollment 9999 → Rejected not found
    registrar_pkg.record_score(9999, 80, v_msg);
    DBMS_OUTPUT.PUT_LINE('T11: ' || v_msg);

    -- ── Step 4: GPA recalculation ─────────────────
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('--- Step 4: Recalculate GPAs ---');

    -- T12: Recalculate GPA of 1001
    registrar_pkg.recalculate_gpa(1001, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('T12: Student 1001 GPA: '
        || NVL(TO_CHAR(v_old_gpa),'NULL') || ' -> ' || v_new_gpa);

    -- T13: Recalculate GPA of 1010
    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('T13: Student 1010 GPA: '
        || NVL(TO_CHAR(v_old_gpa),'NULL') || ' -> ' || v_new_gpa);

    -- ── Step 5: Course report ─────────────────────
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('--- Step 5: Course Report (Computer Science) ---');
    report_pkg.course_report('Computer Science');

    -- ── Step 6: Session summary ───────────────────
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('--- Step 6: Session Summary ---');
    registrar_pkg.print_session_summary;

    -- ── Step 7: Log verification ──────────────────
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('--- Step 7: Log rows for this run ---');
    FOR r IN (
        SELECT action, COUNT(*) AS cnt
          FROM registrar_log
         WHERE log_id > v_start_log_id
         GROUP BY action ORDER BY action
    ) LOOP
        DBMS_OUTPUT.PUT_LINE('  ' || RPAD(r.action,20) || ': ' || r.cnt);
    END LOOP;

    -- ── README ANSWER 3 ───────────────────────────
    -- After ROLLBACK the session counters do NOT
    -- go back to their earlier values. ROLLBACK undoes
    -- DML changes in the database (the INSERT into
    -- enrollments, the UPDATE on students) but it has
    -- no effect on package-level variables in memory.
    -- The counters live in the PL/SQL session state,
    -- not in the database, so they are unaffected by
    -- transaction control. Only reset_session sets
    -- them back to zero explicitly.
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('--- Step 8: ROLLBACK ---');
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Transaction rolled back.');

    -- ── Verify data is back ───────────────────────
    DECLARE
        v_enr_count NUMBER;
        v_log_count NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_enr_count FROM enrollments;
        SELECT COUNT(*) INTO v_log_count
          FROM registrar_log WHERE log_id > v_start_log_id;
        DBMS_OUTPUT.PUT_LINE('Enrollments after rollback : ' || v_enr_count);
        DBMS_OUTPUT.PUT_LINE('Log rows from this test    : ' || v_log_count);
    END;

    -- ── Session summary AFTER rollback ────────────
    -- Counters are still the same (not rolled back)
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('--- Session summary AFTER ROLLBACK ---');
    DBMS_OUTPUT.PUT_LINE('(counters not affected by ROLLBACK)');
    registrar_pkg.print_session_summary;

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('  TEST COMPLETE');
    DBMS_OUTPUT.PUT_LINE('========================================');
END;
/
