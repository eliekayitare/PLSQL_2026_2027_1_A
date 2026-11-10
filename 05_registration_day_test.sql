-- =====================================================================
-- 05_registration_day_test.sql
-- PHASE 4: Registration day integration test
-- Runs in ONE transaction (no COMMIT anywhere) and ends with ROLLBACK,
-- so it can be re-run with identical results.
-- Each test line prints: test id, request, actual result, expected
-- result and PASS / DIFF.
-- =====================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200

DECLARE
    v_start_log   NUMBER;
    v_enr_before  NUMBER;
    v_msg         VARCHAR2(500);
    v_enr_id      NUMBER;
    v_old         NUMBER;
    v_new         NUMBER;
    v_score_b     NUMBER;
    v_score_a     NUMBER;
    v_n           NUMBER;

    PROCEDURE show (p_test IN VARCHAR2, p_request IN VARCHAR2,
                    p_actual IN VARCHAR2, p_expected IN VARCHAR2,
                    p_exact IN BOOLEAN DEFAULT FALSE) IS
        v_ok BOOLEAN;
    BEGIN
        IF p_exact THEN
            v_ok := UPPER(p_actual) = UPPER(p_expected);
        ELSE
            v_ok := UPPER(p_actual) LIKE UPPER(p_expected) || '%';
        END IF;
        DBMS_OUTPUT.PUT_LINE(RPAD(p_test, 4) || RPAD(p_request, 34) ||
                             'Actual: ' || p_actual);
        DBMS_OUTPUT.PUT_LINE(RPAD(' ', 38) || 'Expected: ' || p_expected ||
                             '   -> ' || CASE WHEN v_ok THEN 'PASS' ELSE 'DIFF' END);
    END show;
BEGIN
    -- Baselines for this run
    SELECT NVL(MAX(log_id), 0) INTO v_start_log FROM registrar_log;
    SELECT COUNT(*)            INTO v_enr_before FROM enrollments;
    DBMS_OUTPUT.PUT_LINE('Baseline: enrollments=' || v_enr_before ||
                         ', last log_id=' || v_start_log);

    -- ---------------------------------------------------------------
    -- Step 1: Test conditions
    -- ---------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== STEP 1: Test conditions ===');
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses  SET max_students = 3     WHERE course_id  = 115;
    DBMS_OUTPUT.PUT_LINE('Student 1049 -> Suspended, course 115 max_students -> 3');

    -- ---------------------------------------------------------------
    -- Step 2: Enrollment requests (cursor FOR loop over a query)
    -- ---------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== STEP 2: Enrollment requests ===');
    FOR r IN (
        SELECT 'T1' test_id, 1010 student_id, 103 course_id, 'Enrolled' expected FROM dual
        UNION ALL SELECT 'T2', 1001, 101, 'Rejected: ALREADY ENROLLED'    FROM dual
        UNION ALL SELECT 'T3', 1016, 110, 'Rejected: GPA TOO LOW'         FROM dual
        UNION ALL SELECT 'T4', 1049, 104, 'Rejected: STUDENT NOT ACTIVE'  FROM dual
        UNION ALL SELECT 'T5', 1020, 115, 'Rejected: COURSE FULL'         FROM dual
        UNION ALL SELECT 'T6', 9999, 101, 'Rejected: STUDENT NOT FOUND'   FROM dual
        UNION ALL SELECT 'T7', 1030, 999, 'Rejected: COURSE NOT FOUND'    FROM dual
    ) LOOP
        pr_enroll_student(r.student_id, r.course_id, v_msg);
        show(r.test_id, 'Enroll ' || r.student_id || ' in ' || r.course_id,
             v_msg, r.expected);
    END LOOP;

    -- ---------------------------------------------------------------
    -- Step 3: Scores
    -- ---------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== STEP 3: Scores ===');

    -- T8: enrollment id found with SQL, not typed
    SELECT MAX(enrollment_id) INTO v_enr_id
      FROM enrollments
     WHERE student_id = 1010 AND course_id = 103;
    pr_record_score(v_enr_id, 87.3, v_msg);
    show('T8', 'Score 87.3, 1010 in 103 (id ' || v_enr_id || ')',
         v_msg, 'Score saved: 87.5 (B)', TRUE);

    -- T9
    pr_record_score(3, 91.2, v_msg);
    show('T9', 'Score 91.2, enrollment 3', v_msg, 'Score saved: 91 (A)', TRUE);

    -- T10: must be rejected and the stored score must not change
    SELECT MAX(score) INTO v_score_b FROM enrollments WHERE enrollment_id = 5;
    pr_record_score(5, 105, v_msg);
    SELECT MAX(score) INTO v_score_a FROM enrollments WHERE enrollment_id = 5;
    show('T10', 'Score 105, enrollment 5', v_msg, 'Rejected');
    DBMS_OUTPUT.PUT_LINE(RPAD(' ', 38) || 'Score before=' ||
                         NVL(TO_CHAR(v_score_b), 'NULL') || ', after=' ||
                         NVL(TO_CHAR(v_score_a), 'NULL') || '   -> ' ||
                         CASE WHEN NVL(v_score_b, -1) = NVL(v_score_a, -1)
                              THEN 'unchanged (PASS)' ELSE 'CHANGED (DIFF)' END);

    -- T11
    pr_record_score(9999, 80, v_msg);
    show('T11', 'Score 80, enrollment 9999', v_msg, 'Rejected');

    -- ---------------------------------------------------------------
    -- Step 4: GPA
    -- ---------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== STEP 4: GPA recalculation ===');
    pr_recalculate_gpa(1001, v_old, v_new);
    show('T12', 'Recalculate GPA of 1001',
         TO_CHAR(v_old, 'FM0.00') || ' -> ' || TO_CHAR(v_new, 'FM0.00'),
         '3.80 -> 3.57', TRUE);
    pr_recalculate_gpa(1010, v_old, v_new);
    show('T13', 'Recalculate GPA of 1010',
         TO_CHAR(v_old, 'FM0.00') || ' -> ' || TO_CHAR(v_new, 'FM0.00'),
         '2.80 -> 3.05', TRUE);

    -- ---------------------------------------------------------------
    -- Step 5: Report
    -- ---------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== STEP 5: Course report ===');
    pr_course_report('Computer Science');

    -- ---------------------------------------------------------------
    -- Step 6: Verification (log rows of this run, object status)
    -- ---------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('=== STEP 6: Verification ===');
    DBMS_OUTPUT.PUT_LINE('T14 Log rows for this run (expected: ENROLL 1, ' ||
                         'ENROLL_REJECTED 6, SCORE 2, SCORE_REJECTED 2, GPA_UPDATE 2):');
    FOR l IN (SELECT action, COUNT(*) cnt
                FROM registrar_log
               WHERE log_id > v_start_log
               GROUP BY action
               ORDER BY action) LOOP
        DBMS_OUTPUT.PUT_LINE('      ' || RPAD(l.action, 18) || l.cnt);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Functions and procedures:');
    FOR o IN (SELECT object_name, object_type, status
                FROM user_objects
               WHERE object_type IN ('FUNCTION', 'PROCEDURE')
                 AND (object_name LIKE 'FN\_%' ESCAPE '\'
                   OR object_name LIKE 'PR\_%' ESCAPE '\')
               ORDER BY object_type, object_name) LOOP
        DBMS_OUTPUT.PUT_LINE('      ' || RPAD(o.object_type, 11) ||
                             RPAD(o.object_name, 26) || o.status);
    END LOOP;

    -- ---------------------------------------------------------------
    -- Step 7: Clean up
    -- ---------------------------------------------------------------
    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== STEP 7: After ROLLBACK ===');
    SELECT COUNT(*) INTO v_n FROM enrollments;
    DBMS_OUTPUT.PUT_LINE('T15 Enrollments rows : ' || v_n ||
                         ' (expected 75) -> ' ||
                         CASE WHEN v_n = 75 THEN 'PASS' ELSE 'DIFF' END);
    SELECT COUNT(*) INTO v_n FROM registrar_log WHERE log_id > v_start_log;
    DBMS_OUTPUT.PUT_LINE('    Test rows in log : ' || v_n ||
                         ' (expected 0) -> ' ||
                         CASE WHEN v_n = 0 THEN 'PASS' ELSE 'DIFF' END);
END;
/

-- Independent SQL proof after the block (run after the ROLLBACK):
SELECT COUNT(*) AS enrollment_rows FROM enrollments;                    -- 75
SELECT status FROM students WHERE student_id = 1049;                    -- restored
SELECT max_students FROM courses WHERE course_id = 115;                 -- restored
SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_type IN ('FUNCTION', 'PROCEDURE')
   AND status <> 'VALID';                                               -- no rows
