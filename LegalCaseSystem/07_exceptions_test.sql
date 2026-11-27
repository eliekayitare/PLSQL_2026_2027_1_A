-- ============================================================
-- File    : 07_exceptions_test.sql
-- Project : Legal Case Management and Analytics System
-- Part 7  : Custom Exceptions and Full Integration Test
-- Student : Melissa | ID: 28478
-- ============================================================
-- Run AFTER 06_reports_prediction.sql
-- This file:
--   1. Defines and demonstrates custom exceptions
--   2. Runs a full end-to-end integration test
--   3. Verifies all business rules are enforced
-- ============================================================

SET SERVEROUTPUT ON


-- ============================================================
-- PACKAGE: pkg_exceptions
-- Purpose : Declares custom exceptions used across the system
-- ============================================================
CREATE OR REPLACE PACKAGE pkg_exceptions AS

    -- Custom exception numbers (must be between -20000 and -20999)
    ex_inactive_user     EXCEPTION;
    ex_duplicate_case    EXCEPTION;
    ex_invalid_date      EXCEPTION;
    ex_status_reversal   EXCEPTION;
    ex_court_inactive    EXCEPTION;
    ex_judge_inactive    EXCEPTION;
    ex_hearing_limit     EXCEPTION;
    ex_case_not_found    EXCEPTION;

    PRAGMA EXCEPTION_INIT(ex_inactive_user,   -20010);
    PRAGMA EXCEPTION_INIT(ex_duplicate_case,  -20011);
    PRAGMA EXCEPTION_INIT(ex_invalid_date,    -20012);
    PRAGMA EXCEPTION_INIT(ex_status_reversal, -20001);
    PRAGMA EXCEPTION_INIT(ex_court_inactive,  -20013);
    PRAGMA EXCEPTION_INIT(ex_judge_inactive,  -20014);
    PRAGMA EXCEPTION_INIT(ex_hearing_limit,   -20002);
    PRAGMA EXCEPTION_INIT(ex_case_not_found,  -20015);

END pkg_exceptions;
/


-- ============================================================
-- PROCEDURE: pr_safe_register_case
-- Purpose : Wraps pr_register_case with custom exception handling
-- ============================================================
CREATE OR REPLACE PROCEDURE pr_safe_register_case(
    p_case_number IN  tbl_cases.case_number%TYPE,
    p_case_type   IN  tbl_cases.case_type%TYPE,
    p_filing_date IN  tbl_cases.filing_date%TYPE,
    p_court_id    IN  tbl_cases.court_id%TYPE,
    p_act_name    IN  tbl_cases.act_name%TYPE,
    p_section     IN  tbl_cases.section_number%TYPE,
    p_description IN  tbl_cases.description%TYPE,
    p_created_by  IN  tbl_cases.created_by%TYPE
) AS
    v_message VARCHAR2(200);
BEGIN
    pr_register_case(
        p_case_number, p_case_type, p_filing_date,
        p_court_id, p_act_name, p_section,
        p_description, p_created_by, v_message
    );

    IF v_message LIKE 'Rejected:%' THEN
        DBMS_OUTPUT.PUT_LINE('[REJECTED] ' || v_message);
    ELSE
        DBMS_OUTPUT.PUT_LINE('[SUCCESS]  ' || v_message);
    END IF;

EXCEPTION
    WHEN pkg_exceptions.ex_inactive_user THEN
        DBMS_OUTPUT.PUT_LINE('[ERROR] Inactive user tried to register a case');
    WHEN pkg_exceptions.ex_duplicate_case THEN
        DBMS_OUTPUT.PUT_LINE('[ERROR] Duplicate case number: ' || p_case_number);
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('[ERROR] Unexpected: ' || SQLERRM);
END;
/


-- ============================================================
-- FULL INTEGRATION TEST
-- Tests all business rules end to end
-- ============================================================
BEGIN
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('  FULL INTEGRATION TEST');
    DBMS_OUTPUT.PUT_LINE('  Legal Case Management System');
    DBMS_OUTPUT.PUT_LINE('========================================');
END;
/

-- ── TEST 1: Register a valid case ────────────────────────────
PROMPT === TEST 1: Register valid case ===
DECLARE v_msg VARCHAR2(200); BEGIN
    pr_register_case('INT001','Criminal',DATE '2023-05-10',1,
        'Indian Penal Code','302','Murder case',2,v_msg);
    DBMS_OUTPUT.PUT_LINE('T1: ' || v_msg);
END;
/

-- ── TEST 2: Duplicate case number (R1) ──────────────────────
PROMPT === TEST 2: Duplicate case number (should reject) ===
DECLARE v_msg VARCHAR2(200); BEGIN
    pr_register_case('INT001','Civil',DATE '2023-06-01',1,
        'Civil Code','9','Duplicate test',2,v_msg);
    DBMS_OUTPUT.PUT_LINE('T2: ' || v_msg);
END;
/

-- ── TEST 3: Future filing date (R2) ─────────────────────────
PROMPT === TEST 3: Future filing date (should reject) ===
DECLARE v_msg VARCHAR2(200); BEGIN
    pr_register_case('INT002','Civil',SYSDATE+30,1,
        'Civil Code','9','Future date test',2,v_msg);
    DBMS_OUTPUT.PUT_LINE('T3: ' || v_msg);
END;
/

-- ── TEST 4: Inactive court (R3) ──────────────────────────────
PROMPT === TEST 4: Inactive court (should reject) ===
BEGIN
    UPDATE tbl_courts SET status = 'Inactive' WHERE court_id = 2;
    COMMIT;
END;
/
DECLARE v_msg VARCHAR2(200); BEGIN
    pr_register_case('INT003','Civil',DATE '2023-01-01',2,
        'Civil Code','9','Inactive court test',2,v_msg);
    DBMS_OUTPUT.PUT_LINE('T4: ' || v_msg);
END;
/
BEGIN
    UPDATE tbl_courts SET status = 'Active' WHERE court_id = 2;
    COMMIT;
END;
/

-- ── TEST 5: Assign judge to case ────────────────────────────
PROMPT === TEST 5: Assign judge ===
DECLARE v_msg VARCHAR2(200);
        v_cid NUMBER;
BEGIN
    SELECT case_id INTO v_cid FROM tbl_cases WHERE case_number = 'INT001';
    pr_assign_judge(v_cid, 1, 2, v_msg);
    DBMS_OUTPUT.PUT_LINE('T5: ' || v_msg);
END;
/

-- ── TEST 6: Schedule hearing ────────────────────────────────
PROMPT === TEST 6: Schedule hearing ===
DECLARE v_msg VARCHAR2(200);
        v_cid NUMBER;
BEGIN
    SELECT case_id INTO v_cid FROM tbl_cases WHERE case_number = 'INT001';
    pr_schedule_hearing(v_cid, SYSDATE+60, 'First Hearing', 1, 2, v_msg);
    DBMS_OUTPUT.PUT_LINE('T6: ' || v_msg);
END;
/

-- ── TEST 7: Status reversal via trigger (R7) ─────────────────
PROMPT === TEST 7: Status reversal (trigger should block) ===
DECLARE v_cid NUMBER; BEGIN
    SELECT case_id INTO v_cid FROM tbl_cases WHERE case_number = 'INT001';
    BEGIN
        UPDATE tbl_cases SET status = 'Filed' WHERE case_id = v_cid;
        DBMS_OUTPUT.PUT_LINE('T7: ERROR - should have been blocked');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('T7: Correctly blocked - ' || SQLERRM);
    END;
END;
/

-- ── TEST 8: Record decision ─────────────────────────────────
PROMPT === TEST 8: Record decision ===
DECLARE v_msg VARCHAR2(200);
        v_cid NUMBER;
BEGIN
    SELECT case_id INTO v_cid FROM tbl_cases WHERE case_number = 'INT001';
    -- First move to Decision status
    pr_update_case_status(v_cid, 'Decision', 2, v_msg);
    DBMS_OUTPUT.PUT_LINE('T8a: ' || v_msg);
    -- Record the decision
    pr_record_decision(v_cid, 1, SYSDATE, 'Convicted',
        'Found guilty of charges', 3, v_msg);
    DBMS_OUTPUT.PUT_LINE('T8b: ' || v_msg);
END;
/

-- ── TEST 9: Inactive user action (R8) ───────────────────────
PROMPT === TEST 9: Inactive user (should reject) ===
BEGIN
    INSERT INTO tbl_users VALUES
        (seq_user_id.NEXTVAL,'inactive01','Inactive User',
         'inactive@test.com','Clerk','Inactive',SYSDATE);
    COMMIT;
END;
/
DECLARE
    v_msg   VARCHAR2(200);
    v_uid   NUMBER;
BEGIN
    SELECT user_id INTO v_uid FROM tbl_users WHERE username = 'inactive01';
    pr_register_case('INT004','Civil',DATE '2023-01-01',1,
        'Civil Code','9','Inactive user test',v_uid,v_msg);
    DBMS_OUTPUT.PUT_LINE('T9: ' || v_msg);
END;
/

-- ── TEST 10: pkg_case_management get_case_summary ───────────
PROMPT === TEST 10: Case summary via package ===
DECLARE v_cid NUMBER; BEGIN
    SELECT case_id INTO v_cid FROM tbl_cases WHERE case_number = 'INT001';
    pkg_case_management.get_case_summary(v_cid);
END;
/

-- ── TEST 11: AI assistant keyword search ────────────────────
PROMPT === TEST 11: AI assistant search ===
BEGIN pkg_ai_assistant.search_cases('Penal Code'); END;
/

-- ── TEST 12: AI assistant ask ────────────────────────────────
PROMPT === TEST 12: AI assistant ask ===
BEGIN pkg_ai_assistant.ask('What is the total number of cases?'); END;
/
BEGIN pkg_ai_assistant.ask('How many criminal cases are pending?'); END;
/
BEGIN pkg_ai_assistant.ask('Which judge has the most pending cases?'); END;
/

-- ── TEST 13: Bulk operations ─────────────────────────────────
PROMPT === TEST 13: Bulk priority update ===
DECLARE v_cnt NUMBER; BEGIN
    pr_bulk_update_priority(100, 'Urgent', v_cnt);
END;
/

-- ── TEST 14: Prediction ─────────────────────────────────────
PROMPT === TEST 14: Backlog prediction ===
EXEC pr_predict_backlog;

-- ── TEST 15: Audit log check ────────────────────────────────
PROMPT === TEST 15: Audit log ===
SELECT action, old_value, new_value,
       TO_CHAR(changed_at,'DD-MON-YYYY HH24:MI') AS changed_at
  FROM tbl_case_history
 WHERE case_id = (SELECT case_id FROM tbl_cases WHERE case_number = 'INT001')
 ORDER BY history_id;

-- ── VERIFY: All objects valid ───────────────────────────────
PROMPT === Object Validity Check ===
SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_type IN ('TABLE','PROCEDURE','FUNCTION','PACKAGE','TRIGGER','VIEW')
   AND status = 'INVALID'
 ORDER BY object_type, object_name;

SELECT 'All objects VALID' AS result FROM dual
 WHERE NOT EXISTS (
     SELECT 1 FROM user_objects
      WHERE object_type IN ('PROCEDURE','FUNCTION','PACKAGE','TRIGGER','VIEW')
        AND status = 'INVALID');
