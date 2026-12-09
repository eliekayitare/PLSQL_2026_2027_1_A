-- ============================================================
-- File    : 03_procedures_functions.sql
-- Project : Legal Case Management and Analytics System
-- Part 3  : Core Procedures and Functions
-- Student : Melissa | ID: 28478
-- ============================================================
-- Run AFTER 02_data_loading.sql
-- ============================================================

SET SERVEROUTPUT ON


-- ============================================================
-- FUNCTION: fn_check_user_role
-- Purpose : Checks if a user has the required role
-- Params  : p_user_id IN NUMBER, p_required_role IN VARCHAR2
-- Returns : 'OK' or error message
-- ============================================================
CREATE OR REPLACE FUNCTION fn_check_user_role(
    p_user_id      IN NUMBER,
    p_required_role IN VARCHAR2
) RETURN VARCHAR2 IS
    v_role   tbl_users.role%TYPE;
    v_status tbl_users.status%TYPE;
BEGIN
    SELECT role, status INTO v_role, v_status
      FROM tbl_users WHERE user_id = p_user_id;

    IF v_status = 'Inactive' THEN
        RETURN 'User account is inactive';
    END IF;

    -- Check if the user's role matches any of the required roles
    DECLARE
        v_match NUMBER := 0;
    BEGIN
        SELECT COUNT(*) INTO v_match
          FROM dual
         WHERE INSTR(',' || p_required_role || ',',
                     ',' || v_role || ',') > 0;
        IF v_match = 0 THEN
            RETURN 'Access denied. Required role: ' || p_required_role;
        END IF;
    END;

    RETURN 'OK';
EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN 'User not found';
END;
/


-- ============================================================
-- FUNCTION: fn_days_pending
-- Purpose : Returns how many days a case has been pending
-- Params  : p_case_id IN NUMBER
-- Returns : NUMBER of days or NULL if case not found
-- ============================================================
CREATE OR REPLACE FUNCTION fn_days_pending(
    p_case_id IN tbl_cases.case_id%TYPE
) RETURN NUMBER IS
    v_filing_date tbl_cases.filing_date%TYPE;
    v_status      tbl_cases.status%TYPE;
BEGIN
    SELECT filing_date, status INTO v_filing_date, v_status
      FROM tbl_cases WHERE case_id = p_case_id;

    IF v_status IN ('Disposed','Dismissed','Transferred') THEN
        RETURN NULL;
    END IF;

    RETURN TRUNC(SYSDATE - v_filing_date);
EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN NULL;
END;
/


-- ============================================================
-- FUNCTION: fn_judge_pending_count
-- Purpose : Returns the number of pending cases for a judge
-- Params  : p_judge_id IN NUMBER
-- Returns : NUMBER
-- ============================================================
CREATE OR REPLACE FUNCTION fn_judge_pending_count(
    p_judge_id IN tbl_judges.judge_id%TYPE
) RETURN NUMBER IS
    v_count NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_count
      FROM tbl_cases
     WHERE judge_id = p_judge_id
       AND status NOT IN ('Disposed','Dismissed','Transferred');
    RETURN v_count;
END;
/


-- ============================================================
-- FUNCTION: fn_case_exists
-- Purpose : Checks if a case number already exists
-- Params  : p_case_number IN VARCHAR2
-- Returns : 'Y' or 'N'
-- ============================================================
CREATE OR REPLACE FUNCTION fn_case_exists(
    p_case_number IN tbl_cases.case_number%TYPE
) RETURN VARCHAR2 IS
    v_count NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_count
      FROM tbl_cases WHERE case_number = p_case_number;
    RETURN CASE WHEN v_count > 0 THEN 'Y' ELSE 'N' END;
END;
/


-- ============================================================
-- PROCEDURE: pr_register_case
-- Purpose : Registers a new case with all business rule checks
-- Params  : p_case_number  IN, p_case_type    IN,
--           p_filing_date  IN, p_court_id      IN,
--           p_act_name     IN, p_section       IN,
--           p_description  IN, p_created_by    IN,
--           p_message      OUT VARCHAR2
-- Rules   : R1-R4
-- ============================================================
CREATE OR REPLACE PROCEDURE pr_register_case(
    p_case_number IN tbl_cases.case_number%TYPE,
    p_case_type   IN tbl_cases.case_type%TYPE,
    p_filing_date IN tbl_cases.filing_date%TYPE,
    p_court_id    IN tbl_cases.court_id%TYPE,
    p_act_name    IN tbl_cases.act_name%TYPE,
    p_section     IN tbl_cases.section_number%TYPE,
    p_description IN tbl_cases.description%TYPE,
    p_created_by  IN tbl_cases.created_by%TYPE,
    p_message     OUT VARCHAR2
) AS
    v_role_check  VARCHAR2(200);
    v_court_status tbl_courts.status%TYPE;
    v_new_case_id NUMBER;
BEGIN
    -- Check user role (Clerk or Admin only)
    v_role_check := fn_check_user_role(p_created_by, 'Clerk,Admin');
    IF v_role_check <> 'OK' THEN
        p_message := 'Rejected: ' || v_role_check;
        RETURN;
    END IF;

    -- R1: Case number must not already exist
    IF fn_case_exists(p_case_number) = 'Y' THEN
        p_message := 'Rejected: Case number ' || p_case_number || ' already exists';
        RETURN;
    END IF;

    -- R2: Filing date must not be in the future
    IF p_filing_date > SYSDATE THEN
        p_message := 'Rejected: Filing date cannot be in the future';
        RETURN;
    END IF;

    -- R3: Court must be active
    BEGIN
        SELECT status INTO v_court_status
          FROM tbl_courts WHERE court_id = p_court_id;
        IF v_court_status = 'Inactive' THEN
            p_message := 'Rejected: Court is inactive';
            RETURN;
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_message := 'Rejected: Court not found';
            RETURN;
    END;

    -- Insert the case
    INSERT INTO tbl_cases (
        case_id, case_number, case_type, filing_date,
        court_id, status, priority, act_name,
        section_number, description, created_by, created_at
    ) VALUES (
        seq_case_id.NEXTVAL, p_case_number, p_case_type, p_filing_date,
        p_court_id, 'Filed', 'Normal', p_act_name,
        p_section, p_description, p_created_by, SYSDATE
    ) RETURNING case_id INTO v_new_case_id;

    -- Log the action
    INSERT INTO tbl_case_history (
        history_id, case_id, action, old_value,
        new_value, changed_by, changed_at
    ) VALUES (
        seq_history_id.NEXTVAL, v_new_case_id, 'CASE_FILED',
        NULL, 'Filed', p_created_by, SYSDATE
    );

    p_message := 'Case registered successfully. Case ID: ' || v_new_case_id;
END;
/


-- ============================================================
-- PROCEDURE: pr_assign_judge
-- Purpose : Assigns a judge to a case
-- Params  : p_case_id    IN, p_judge_id  IN,
--           p_assigned_by IN, p_message  OUT VARCHAR2
-- Rules   : R4, R5
-- ============================================================
CREATE OR REPLACE PROCEDURE pr_assign_judge(
    p_case_id     IN tbl_cases.case_id%TYPE,
    p_judge_id    IN tbl_judges.judge_id%TYPE,
    p_assigned_by IN tbl_users.user_id%TYPE,
    p_message     OUT VARCHAR2
) AS
    v_role_check   VARCHAR2(200);
    v_judge_status tbl_judges.status%TYPE;
    v_old_judge    NUMBER;
    v_pending      NUMBER;
BEGIN
    -- Check user role
    v_role_check := fn_check_user_role(p_assigned_by, 'Clerk,Admin');
    IF v_role_check <> 'OK' THEN
        p_message := 'Rejected: ' || v_role_check;
        RETURN;
    END IF;

    -- R4: Judge must be active
    BEGIN
        SELECT status INTO v_judge_status
          FROM tbl_judges WHERE judge_id = p_judge_id;
        IF v_judge_status <> 'Active' THEN
            p_message := 'Rejected: Judge is not active';
            RETURN;
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_message := 'Rejected: Judge not found';
            RETURN;
    END;

    -- R5: Warn if judge already has more than 50 pending cases
    v_pending := fn_judge_pending_count(p_judge_id);
    IF v_pending > 50 THEN
        -- Insert a HIGH_WORKLOAD alert
        INSERT INTO tbl_alerts (
            alert_id, case_id, alert_type, message, severity, status
        ) VALUES (
            seq_alert_id.NEXTVAL, p_case_id, 'HIGH_WORKLOAD',
            'Judge assigned has ' || v_pending || ' pending cases',
            'High', 'Open'
        );
    END IF;

    -- Get old judge for history
    SELECT NVL(judge_id, 0) INTO v_old_judge
      FROM tbl_cases WHERE case_id = p_case_id;

    -- Assign judge
    UPDATE tbl_cases SET judge_id = p_judge_id
     WHERE case_id = p_case_id;

    IF SQL%ROWCOUNT = 0 THEN
        p_message := 'Rejected: Case not found';
        RETURN;
    END IF;

    -- Log
    INSERT INTO tbl_case_history (
        history_id, case_id, action, old_value,
        new_value, changed_by, changed_at
    ) VALUES (
        seq_history_id.NEXTVAL, p_case_id, 'JUDGE_ASSIGNED',
        CASE WHEN v_old_judge = 0 THEN 'None' ELSE TO_CHAR(v_old_judge) END,
        TO_CHAR(p_judge_id), p_assigned_by, SYSDATE
    );

    p_message := 'Judge assigned successfully to case ' || p_case_id;
END;
/


-- ============================================================
-- PROCEDURE: pr_schedule_hearing
-- Purpose : Schedules a hearing for a case
-- Params  : p_case_id      IN, p_hearing_date IN,
--           p_hearing_type IN, p_judge_id     IN,
--           p_scheduled_by IN, p_message      OUT VARCHAR2
-- Rules   : R5, R6
-- ============================================================
CREATE OR REPLACE PROCEDURE pr_schedule_hearing(
    p_case_id      IN tbl_cases.case_id%TYPE,
    p_hearing_date IN tbl_hearings.hearing_date%TYPE,
    p_hearing_type IN tbl_hearings.hearing_type%TYPE,
    p_judge_id     IN tbl_judges.judge_id%TYPE,
    p_scheduled_by IN tbl_users.user_id%TYPE,
    p_message      OUT VARCHAR2
) AS
    v_role_check   VARCHAR2(200);
    v_daily_count  NUMBER;
    v_case_status  tbl_cases.status%TYPE;
BEGIN
    -- Check user role
    v_role_check := fn_check_user_role(p_scheduled_by, 'Clerk,Admin');
    IF v_role_check <> 'OK' THEN
        p_message := 'Rejected: ' || v_role_check;
        RETURN;
    END IF;

    -- Case must exist and not be disposed
    BEGIN
        SELECT status INTO v_case_status
          FROM tbl_cases WHERE case_id = p_case_id;
        IF v_case_status IN ('Disposed','Dismissed','Transferred') THEN
            p_message := 'Rejected: Case is already ' || v_case_status;
            RETURN;
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_message := 'Rejected: Case not found';
            RETURN;
    END;

    -- R6: Judge cannot have more than 10 hearings on the same day
    SELECT COUNT(*) INTO v_daily_count
      FROM tbl_hearings
     WHERE judge_id     = p_judge_id
       AND TRUNC(hearing_date) = TRUNC(p_hearing_date);

    IF v_daily_count >= 10 THEN
        p_message := 'Rejected: Judge already has ' || v_daily_count
                     || ' hearings on ' || TO_CHAR(p_hearing_date,'DD-MON-YYYY');
        RETURN;
    END IF;

    -- Insert hearing
    INSERT INTO tbl_hearings (
        hearing_id, case_id, hearing_date, hearing_type,
        judge_id, created_by, created_at
    ) VALUES (
        seq_hearing_id.NEXTVAL, p_case_id, p_hearing_date,
        p_hearing_type, p_judge_id, p_scheduled_by, SYSDATE
    );

    -- Update case status to Hearing if still Filed
    UPDATE tbl_cases SET status = 'Hearing'
     WHERE case_id = p_case_id AND status = 'Filed';

    -- Log
    INSERT INTO tbl_case_history (
        history_id, case_id, action, old_value,
        new_value, changed_by, changed_at
    ) VALUES (
        seq_history_id.NEXTVAL, p_case_id, 'HEARING_SCHEDULED',
        NULL, TO_CHAR(p_hearing_date,'DD-MON-YYYY') || ' ' || p_hearing_type,
        p_scheduled_by, SYSDATE
    );

    p_message := 'Hearing scheduled for ' || TO_CHAR(p_hearing_date,'DD-MON-YYYY');
END;
/


-- ============================================================
-- PROCEDURE: pr_record_decision
-- Purpose : Records the final decision for a case
-- Params  : p_case_id       IN, p_judge_id      IN,
--           p_decision_date IN, p_decision_type IN,
--           p_summary       IN, p_recorded_by   IN,
--           p_message       OUT VARCHAR2
-- Rules   : R2, R7
-- ============================================================
CREATE OR REPLACE PROCEDURE pr_record_decision(
    p_case_id       IN tbl_cases.case_id%TYPE,
    p_judge_id      IN tbl_judges.judge_id%TYPE,
    p_decision_date IN tbl_decisions.decision_date%TYPE,
    p_decision_type IN tbl_decisions.decision_type%TYPE,
    p_summary       IN tbl_decisions.summary%TYPE,
    p_recorded_by   IN tbl_users.user_id%TYPE,
    p_message       OUT VARCHAR2
) AS
    v_role_check  VARCHAR2(200);
    v_filing_date tbl_cases.filing_date%TYPE;
    v_old_status  tbl_cases.status%TYPE;
BEGIN
    -- Check user role
    v_role_check := fn_check_user_role(p_recorded_by, 'Judge,Admin');
    IF v_role_check <> 'OK' THEN
        p_message := 'Rejected: ' || v_role_check;
        RETURN;
    END IF;

    -- Get case details
    BEGIN
        SELECT filing_date, status INTO v_filing_date, v_old_status
          FROM tbl_cases WHERE case_id = p_case_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_message := 'Rejected: Case not found';
            RETURN;
    END;

    -- R2: Decision date cannot be before filing date
    IF p_decision_date < v_filing_date THEN
        p_message := 'Rejected: Decision date cannot be before filing date';
        RETURN;
    END IF;

    -- R7: Status must move forward (not already disposed)
    IF v_old_status IN ('Disposed','Dismissed') THEN
        p_message := 'Rejected: Case is already ' || v_old_status;
        RETURN;
    END IF;

    -- Insert decision
    INSERT INTO tbl_decisions (
        decision_id, case_id, judge_id, decision_date,
        decision_type, summary, recorded_by, recorded_at
    ) VALUES (
        seq_decision_id.NEXTVAL, p_case_id, p_judge_id,
        p_decision_date, p_decision_type, p_summary,
        p_recorded_by, SYSDATE
    );

    -- Update case status to Disposed
    UPDATE tbl_cases
       SET status        = 'Disposed',
           decision_date = p_decision_date,
           disposal_type = p_decision_type,
           judge_id      = p_judge_id
     WHERE case_id = p_case_id;

    -- Log
    INSERT INTO tbl_case_history (
        history_id, case_id, action, old_value,
        new_value, changed_by, changed_at
    ) VALUES (
        seq_history_id.NEXTVAL, p_case_id, 'DECISION_RECORDED',
        v_old_status, 'Disposed - ' || p_decision_type,
        p_recorded_by, SYSDATE
    );

    p_message := 'Decision recorded. Case ' || p_case_id || ' disposed as ' || p_decision_type;
END;
/


-- ============================================================
-- PROCEDURE: pr_update_case_status
-- Purpose : Updates case status enforcing lifecycle order
-- R7: Status can only move forward in lifecycle
-- ============================================================
CREATE OR REPLACE PROCEDURE pr_update_case_status(
    p_case_id    IN tbl_cases.case_id%TYPE,
    p_new_status IN tbl_cases.status%TYPE,
    p_updated_by IN tbl_users.user_id%TYPE,
    p_message    OUT VARCHAR2
) AS
    v_role_check VARCHAR2(200);
    v_old_status tbl_cases.status%TYPE;
    -- Lifecycle order
    v_old_order  NUMBER;
    v_new_order  NUMBER;
BEGIN
    v_role_check := fn_check_user_role(p_updated_by, 'Clerk,Judge,Admin');
    IF v_role_check <> 'OK' THEN
        p_message := 'Rejected: ' || v_role_check;
        RETURN;
    END IF;

    SELECT status INTO v_old_status FROM tbl_cases WHERE case_id = p_case_id;

    -- Assign lifecycle order numbers
    v_old_order := CASE v_old_status
        WHEN 'Filed'       THEN 1
        WHEN 'Hearing'     THEN 2
        WHEN 'Decision'    THEN 3
        WHEN 'Disposed'    THEN 4
        WHEN 'Dismissed'   THEN 4
        WHEN 'Transferred' THEN 4
        ELSE 0 END;

    v_new_order := CASE p_new_status
        WHEN 'Filed'       THEN 1
        WHEN 'Hearing'     THEN 2
        WHEN 'Decision'    THEN 3
        WHEN 'Disposed'    THEN 4
        WHEN 'Dismissed'   THEN 4
        WHEN 'Transferred' THEN 4
        ELSE 0 END;

    -- R7: Cannot go backwards
    IF v_new_order < v_old_order THEN
        p_message := 'Rejected: Cannot move status from '
                     || v_old_status || ' back to ' || p_new_status;
        RETURN;
    END IF;

    UPDATE tbl_cases SET status = p_new_status WHERE case_id = p_case_id;

    INSERT INTO tbl_case_history (
        history_id, case_id, action, old_value,
        new_value, changed_by, changed_at
    ) VALUES (
        seq_history_id.NEXTVAL, p_case_id, 'STATUS_CHANGE',
        v_old_status, p_new_status, p_updated_by, SYSDATE
    );

    p_message := 'Status updated from ' || v_old_status || ' to ' || p_new_status;
EXCEPTION
    WHEN NO_DATA_FOUND THEN p_message := 'Rejected: Case not found';
END;
/


-- ============================================================
-- Test all procedures and functions
-- ============================================================
PROMPT === fn_days_pending test ===
SELECT case_id, case_number, fn_days_pending(case_id) AS days_pending
  FROM tbl_cases WHERE ROWNUM <= 5;

PROMPT === fn_judge_pending_count test ===
SELECT judge_id, full_name, fn_judge_pending_count(judge_id) AS pending
  FROM tbl_judges;

PROMPT === pr_register_case test ===
DECLARE v_msg VARCHAR2(200); BEGIN
    pr_register_case('NEW001','Criminal',DATE '2024-01-15',1,
        'Indian Penal Code','302','Test case',2,v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);
END;
/

PROMPT === pr_assign_judge test ===
DECLARE v_msg VARCHAR2(200); BEGIN
    pr_assign_judge(
        (SELECT case_id FROM tbl_cases WHERE case_number='NEW001'),
        1, 2, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);
END;
/

PROMPT === pr_schedule_hearing test ===
DECLARE v_msg VARCHAR2(200); BEGIN
    pr_schedule_hearing(
        (SELECT case_id FROM tbl_cases WHERE case_number='NEW001'),
        SYSDATE + 30, 'First Hearing', 1, 2, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);
END;
/

PROMPT === pr_update_case_status (backward - should fail) ===
DECLARE v_msg VARCHAR2(200); BEGIN
    pr_update_case_status(
        (SELECT case_id FROM tbl_cases WHERE case_number='NEW001'),
        'Filed', 2, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);
END;
/
