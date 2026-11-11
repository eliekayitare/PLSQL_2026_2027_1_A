
-- =========================================================
-- INSY 8311 - ASSIGNMENT 4
-- THE AUCA REGISTRAR MODULE
-- FILE: 04_batch_and_reports.sql
-- Author: Familoni Isaac Enioluwa | ID: 26835
-- =========================================================

SET SERVEROUTPUT ON;

-- =========================================================
-- SECTION 1: BATCH GPA RECALCULATION
-- Purpose: Tests batch GPA recalculation using the default
-- minimum graded courses and named notation with 3.
-- Rules: R7, R8, R9.
-- =========================================================

-- Save the current transaction state so the test changes
-- can be undone after displaying the results.
SAVEPOINT phase3_gpa_test;

DECLARE
    v_changed NUMBER;
    v_unchanged NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('====================================');
    DBMS_OUTPUT.PUT_LINE('BATCH GPA RECALCULATION TEST');
    DBMS_OUTPUT.PUT_LINE('====================================');

    -- Test 1: Use the default minimum graded courses (1).
    pr_recalculate_all_gpas(
        p_changed => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('TEST 1: DEFAULT MINIMUM (1)');
    DBMS_OUTPUT.PUT_LINE('Changed GPAs: ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('Unchanged GPAs: ' || v_unchanged);

    -- Test 2: Use named notation with minimum 3 graded courses.
    pr_recalculate_all_gpas(
        p_min_graded => 3,
        p_changed => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('TEST 2: MINIMUM GRADED COURSES = 3');
    DBMS_OUTPUT.PUT_LINE('Changed GPAs: ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('Unchanged GPAs: ' || v_unchanged);

    DBMS_OUTPUT.PUT_LINE('====================================');
END;
/

-- Undo the GPA changes made during the test.
-- The procedure itself does not COMMIT or ROLLBACK.
ROLLBACK TO phase3_gpa_test;

-- =========================================================
-- SECTION 2: COURSE REPORT TESTS
-- Purpose: Tests positional notation, named notation and
-- the default parameter of PR_COURSE_REPORT.
-- Rules: R3, R6, R9.
-- =========================================================

-- Test 1: Positional notation for Computer Science.
BEGIN
    DBMS_OUTPUT.PUT_LINE(
        'TEST 1: COMPUTER SCIENCE DEPARTMENT'
    );

    pr_course_report('Computer Science');
END;
/

-- Test 2: Named notation for English.
BEGIN
    DBMS_OUTPUT.PUT_LINE(
        'TEST 2: ENGLISH DEPARTMENT'
    );

    pr_course_report(
        p_department => 'English'
    );
END;
/

-- Test 3: No argument, so all departments are displayed.
BEGIN
    DBMS_OUTPUT.PUT_LINE(
        'TEST 3: ALL DEPARTMENTS'
    );

    pr_course_report;
END;
/

-- =========================================================
-- SECTION 3: VERIFY BATCH AND REPORT PROCEDURES
-- Purpose: Confirms both Phase 3 procedures are VALID.
-- =========================================================

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_type = 'PROCEDURE'
  AND object_name IN (
      'PR_RECALCULATE_ALL_GPAS',
      'PR_COURSE_REPORT'
  )
ORDER BY object_name;

-- =========================================================
-- END OF FILE 04_BATCH_AND_REPORTS.SQL
-- =========================================================
