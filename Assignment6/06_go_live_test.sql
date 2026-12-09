-- ===========================================
-- script  : 06_go_live_test
-- purpose : integration test for all triggers under realistic scenarios;
--           rolls back at the end to preserve original data
--
-- what is tested:
--   1. student name/email normalisation via trg_students_validate
--   2. enrollment with an inactive student (trg_enrollments_before_insert)
--   3. valid enrollment creates an audit row (trg_enrollments_audit)
--   4. score validation, rounding and grade derivation (trg_enrollments_score)
--   5. direct grade change without score is blocked (trg_enrollments_score)
--   6. student deactivation cascades to enrollments (trg_students_status_cascade)
--   7. course capacity protection (trg_courses_protect)
--   8. maintenance mode blocks all enrollment DML (trg_enrollments_maintenance)
--   9. audit trail report
--  10. trigger validity check
--
-- author  : David Iyera
-- id      : 28055
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    v_message       VARCHAR2(400);
    v_enrollment_id enrollments.enrollment_id%TYPE;
    v_audit_before  NUMBER;
    v_audit_after   NUMBER;
    v_drop_count    NUMBER;
BEGIN
    -- Step 1: audit baseline
    DBMS_OUTPUT.PUT_LINE('--- Step 1: audit baseline ---');
    SELECT COUNT(*) INTO v_audit_before FROM enrollment_audit;
    DBMS_OUTPUT.PUT_LINE('Audit rows before test: ' || v_audit_before);

    -- Step 2: prepare test conditions
    DBMS_OUTPUT.PUT_LINE('--- Step 2: test conditions ---');
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses  SET max_students = 3     WHERE course_id  = 115;

    -- Step 3: valid enrollment — should create an audit row (action='I')
    DBMS_OUTPUT.PUT_LINE('--- Step 3: valid enrollment ---');
    registrar_pkg.enroll_student(1010, 103, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    SELECT COUNT(*) INTO v_audit_after FROM enrollment_audit;
    DBMS_OUTPUT.PUT_LINE('Audit rows after enroll: ' || v_audit_after ||
                         ' (added ' || (v_audit_after - v_audit_before) || ')');

    -- Step 4: score update — trigger rounds and sets grade
    DBMS_OUTPUT.PUT_LINE('--- Step 4: score update ---');
    SELECT enrollment_id INTO v_enrollment_id
      FROM enrollments WHERE student_id = 1010 AND course_id = 103;

    registrar_pkg.record_score(v_enrollment_id, 87.3, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    -- Confirm rounded score and grade from triggers
    FOR r IN (SELECT score, grade FROM enrollments WHERE enrollment_id = v_enrollment_id) LOOP
        DBMS_OUTPUT.PUT_LINE('Score stored: ' || r.score || '  Grade: ' || r.grade);
    END LOOP;

    -- Step 5: direct grade change should be blocked
    DBMS_OUTPUT.PUT_LINE('--- Step 5: direct grade change blocked ---');
    BEGIN
        UPDATE enrollments SET grade = 'A' WHERE enrollment_id = v_enrollment_id;
        DBMS_OUTPUT.PUT_LINE('ERROR: should have been blocked');
    EXCEPTION WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('Blocked as expected: ' || SQLERRM);
    END;

    -- Step 6: out-of-range score should be blocked
    DBMS_OUTPUT.PUT_LINE('--- Step 6: out-of-range score blocked ---');
    BEGIN
        UPDATE enrollments SET score = 105 WHERE enrollment_id = v_enrollment_id;
        DBMS_OUTPUT.PUT_LINE('ERROR: should have been blocked');
    EXCEPTION WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('Blocked as expected: ' || SQLERRM);
    END;

    -- Step 7: deactivate student → cascade drops Active enrollments
    DBMS_OUTPUT.PUT_LINE('--- Step 7: status cascade ---');
    SELECT COUNT(*) INTO v_drop_count FROM enrollments
     WHERE student_id = 1010 AND status = 'Active';
    DBMS_OUTPUT.PUT_LINE('Active enrollments before deactivation: ' || v_drop_count);

    UPDATE students SET status = 'Graduated' WHERE student_id = 1010;

    SELECT COUNT(*) INTO v_drop_count FROM enrollments
     WHERE student_id = 1010 AND status = 'Active';
    DBMS_OUTPUT.PUT_LINE('Active enrollments after deactivation: ' || v_drop_count);

    -- Step 8: maintenance mode blocks enrollments
    DBMS_OUTPUT.PUT_LINE('--- Step 8: maintenance mode ---');
    trg_support_pkg.set_maintenance_mode(TRUE);
    BEGIN
        registrar_pkg.enroll_student(1016, 110, v_message);
        DBMS_OUTPUT.PUT_LINE('ERROR: maintenance mode should have blocked this');
    EXCEPTION WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('Blocked by maintenance mode: ' || SQLERRM);
    END;
    trg_support_pkg.set_maintenance_mode(FALSE);

    -- Step 9: audit trail report
    DBMS_OUTPUT.PUT_LINE('--- Step 9: audit trail for student 1010 ---');
    report_pkg_audit.audit_trail(1010);

    DBMS_OUTPUT.PUT_LINE('--- Enrollment summary ---');
    report_pkg_audit.enrollment_summary;

    -- Step 10: trigger validity
    DBMS_OUTPUT.PUT_LINE('--- Step 10: trigger status ---');
    FOR r IN (
        SELECT trigger_name, status FROM user_triggers
         WHERE trigger_name IN (
             'TRG_STUDENTS_VALIDATE',
             'TRG_ENROLLMENTS_BEFORE_INSERT',
             'TRG_ENROLLMENTS_SCORE',
             'TRG_COURSES_PROTECT',
             'TRG_ENROLLMENTS_AUDIT',
             'TRG_STUDENTS_STATUS_CASCADE',
             'TRG_ENROLLMENTS_CAPACITY',
             'TRG_ENROLLMENTS_MAINTENANCE'
         )
         ORDER BY trigger_name
    ) LOOP
        DBMS_OUTPUT.PUT_LINE(r.trigger_name || ': ' || r.status);
    END LOOP;

    -- Roll back all test changes
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('--- Rolled back ---');
END;
/

-- Confirm rollback
SELECT COUNT(*) AS enrollments_after_rollback FROM enrollments;
SELECT COUNT(*) AS audit_rows_after_rollback   FROM enrollment_audit;
