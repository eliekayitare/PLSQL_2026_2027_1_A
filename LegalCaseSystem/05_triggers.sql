-- ============================================================
-- File    : 05_triggers.sql
-- Project : Legal Case Management and Analytics System
-- Part 5  : Triggers - Automatic Actions
-- Student : Melissa | ID: 28478
-- ============================================================
-- Four triggers covering automatic audit, status enforcement,
-- long-pending alerts, and judge workload alerts.
-- ============================================================

SET SERVEROUTPUT ON


-- ============================================================
-- TRIGGER 1: trg_case_history_audit
-- Purpose : Automatically records every change to a case row
--           into tbl_case_history (status, judge, priority).
-- Fires   : AFTER UPDATE ON tbl_cases FOR EACH ROW
-- ============================================================
CREATE OR REPLACE TRIGGER trg_case_history_audit
AFTER UPDATE ON tbl_cases
FOR EACH ROW
DECLARE
    v_user_id NUMBER;
BEGIN
    -- Use created_by as the audit user (best proxy available in a row trigger)
    v_user_id := :NEW.created_by;

    -- Log status change
    IF :OLD.status <> :NEW.status THEN
        INSERT INTO tbl_case_history (
            history_id, case_id, action, old_value,
            new_value, changed_by, changed_at, notes
        ) VALUES (
            seq_history_id.NEXTVAL, :NEW.case_id, 'STATUS_CHANGE',
            :OLD.status, :NEW.status, v_user_id, SYSDATE,
            'Automatic audit by trigger'
        );
    END IF;

    -- Log judge assignment change
    IF NVL(:OLD.judge_id, 0) <> NVL(:NEW.judge_id, 0) THEN
        INSERT INTO tbl_case_history (
            history_id, case_id, action, old_value,
            new_value, changed_by, changed_at, notes
        ) VALUES (
            seq_history_id.NEXTVAL, :NEW.case_id, 'JUDGE_ASSIGNED',
            NVL(TO_CHAR(:OLD.judge_id), 'None'),
            NVL(TO_CHAR(:NEW.judge_id), 'None'),
            v_user_id, SYSDATE,
            'Automatic audit by trigger'
        );
    END IF;

    -- Log priority change
    IF NVL(:OLD.priority,'Normal') <> NVL(:NEW.priority,'Normal') THEN
        INSERT INTO tbl_case_history (
            history_id, case_id, action, old_value,
            new_value, changed_by, changed_at, notes
        ) VALUES (
            seq_history_id.NEXTVAL, :NEW.case_id, 'PRIORITY_CHANGED',
            :OLD.priority, :NEW.priority, v_user_id, SYSDATE,
            'Automatic audit by trigger'
        );
    END IF;
END;
/


-- ============================================================
-- TRIGGER 2: trg_block_status_reversal
-- Purpose : Blocks any attempt to move a case status backwards
--           in the lifecycle (enforces R7 at the DML level).
-- Fires   : BEFORE UPDATE ON tbl_cases FOR EACH ROW
-- ============================================================
CREATE OR REPLACE TRIGGER trg_block_status_reversal
BEFORE UPDATE OF status ON tbl_cases
FOR EACH ROW
DECLARE
    v_old_order NUMBER;
    v_new_order NUMBER;
BEGIN
    v_old_order := CASE :OLD.status
        WHEN 'Filed'       THEN 1
        WHEN 'Hearing'     THEN 2
        WHEN 'Decision'    THEN 3
        WHEN 'Disposed'    THEN 4
        WHEN 'Dismissed'   THEN 4
        WHEN 'Transferred' THEN 4
        ELSE 0 END;

    v_new_order := CASE :NEW.status
        WHEN 'Filed'       THEN 1
        WHEN 'Hearing'     THEN 2
        WHEN 'Decision'    THEN 3
        WHEN 'Disposed'    THEN 4
        WHEN 'Dismissed'   THEN 4
        WHEN 'Transferred' THEN 4
        ELSE 0 END;

    IF v_new_order < v_old_order THEN
        RAISE_APPLICATION_ERROR(-20001,
            'Status reversal not allowed: cannot move from '
            || :OLD.status || ' back to ' || :NEW.status);
    END IF;
END;
/


-- ============================================================
-- TRIGGER 3: trg_long_pending_alert
-- Purpose : When a case status is updated and the case has
--           been pending more than 5 years, automatically
--           creates a LONG_PENDING alert if none exists.
-- Fires   : AFTER UPDATE ON tbl_cases FOR EACH ROW
-- ============================================================
CREATE OR REPLACE TRIGGER trg_long_pending_alert
AFTER UPDATE ON tbl_cases
FOR EACH ROW
DECLARE
    v_days   NUMBER;
    v_exists NUMBER;
BEGIN
    -- Only check cases still active
    IF :NEW.status NOT IN ('Disposed','Dismissed','Transferred') THEN
        v_days := TRUNC(SYSDATE - :NEW.filing_date);

        -- Alert threshold: 5 years = 1825 days
        IF v_days > 1825 THEN
            SELECT COUNT(*) INTO v_exists
              FROM tbl_alerts
             WHERE case_id    = :NEW.case_id
               AND alert_type = 'LONG_PENDING'
               AND status     = 'Open';

            IF v_exists = 0 THEN
                INSERT INTO tbl_alerts (
                    alert_id, case_id, alert_type, message,
                    severity, status, created_at
                ) VALUES (
                    seq_alert_id.NEXTVAL, :NEW.case_id,
                    'LONG_PENDING',
                    'Case has been pending for ' || v_days || ' days (over 5 years)',
                    CASE WHEN v_days > 3650 THEN 'Critical' ELSE 'High' END,
                    'Open', SYSDATE
                );
            END IF;
        END IF;
    END IF;
END;
/


-- ============================================================
-- TRIGGER 4: trg_new_case_audit
-- Purpose : Logs CASE_FILED into tbl_case_history on INSERT.
--           Only fires when the case is not registered via
--           pr_register_case (which logs it directly).
--           Kept for direct INSERT scenarios (data loading).
-- Fires   : AFTER INSERT ON tbl_cases FOR EACH ROW
-- ============================================================
CREATE OR REPLACE TRIGGER trg_new_case_audit
AFTER INSERT ON tbl_cases
FOR EACH ROW
DECLARE
    v_exists NUMBER;
BEGIN
    -- Only insert if no history row already exists for this case
    -- (pr_register_case inserts its own history row first)
    SELECT COUNT(*) INTO v_exists
      FROM tbl_case_history
     WHERE case_id = :NEW.case_id AND action = 'CASE_FILED';

    IF v_exists = 0 THEN
        INSERT INTO tbl_case_history (
            history_id, case_id, action, old_value,
            new_value, changed_by, changed_at, notes
        ) VALUES (
            seq_history_id.NEXTVAL, :NEW.case_id, 'CASE_FILED',
            NULL, 'Filed',
            :NEW.created_by, SYSDATE,
            'Case registered: ' || :NEW.case_number
        );
    END IF;
END;
/


-- ============================================================
-- TRIGGER 5: trg_hearing_judge_limit
-- Purpose : Blocks scheduling a hearing if the judge already
--           has 10 or more hearings on that day (R6).
--           Uses a compound trigger to avoid mutating table error.
-- Fires   : BEFORE STATEMENT + BEFORE ROW on tbl_hearings
-- ============================================================
CREATE OR REPLACE TRIGGER trg_hearing_judge_limit
FOR INSERT ON tbl_hearings
COMPOUND TRIGGER

    -- Store new hearing details before each row
    TYPE t_hearing_rec IS RECORD (
        judge_id     NUMBER,
        hearing_date DATE
    );
    TYPE t_hearing_list IS TABLE OF t_hearing_rec INDEX BY PLS_INTEGER;
    v_new_hearings t_hearing_list;
    v_idx          PLS_INTEGER := 0;

BEFORE EACH ROW IS
BEGIN
    v_idx := v_idx + 1;
    v_new_hearings(v_idx).judge_id     := :NEW.judge_id;
    v_new_hearings(v_idx).hearing_date := :NEW.hearing_date;
END BEFORE EACH ROW;

AFTER STATEMENT IS
    v_count NUMBER;
BEGIN
    -- Check each new hearing after the statement completes
    FOR i IN 1..v_new_hearings.COUNT LOOP
        SELECT COUNT(*) INTO v_count
          FROM tbl_hearings
         WHERE judge_id = v_new_hearings(i).judge_id
           AND TRUNC(hearing_date) = TRUNC(v_new_hearings(i).hearing_date);

        IF v_count > 10 THEN
            RAISE_APPLICATION_ERROR(-20002,
                'Judge already has ' || v_count
                || ' hearings on '
                || TO_CHAR(v_new_hearings(i).hearing_date,'DD-MON-YYYY')
                || '. Maximum is 10 per day.');
        END IF;
    END LOOP;
END AFTER STATEMENT;

END trg_hearing_judge_limit;
/


-- ============================================================
-- Confirm triggers are created and valid
-- ============================================================
PROMPT === Triggers Created ===
SELECT trigger_name, trigger_type, triggering_event,
       table_name, status
  FROM user_triggers
 WHERE table_name IN ('TBL_CASES','TBL_HEARINGS')
 ORDER BY trigger_name;


-- ============================================================
-- Test triggers
-- ============================================================

PROMPT === Test trg_block_status_reversal (should fail) ===
BEGIN
    UPDATE tbl_cases SET status = 'Filed'
     WHERE case_id = (SELECT case_id FROM tbl_cases
                       WHERE status = 'Hearing' AND ROWNUM = 1);
    DBMS_OUTPUT.PUT_LINE('ERROR: should have been blocked');
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('Correctly blocked: ' || SQLERRM);
END;
/

PROMPT === Test trg_new_case_audit (register a new case) ===
DECLARE v_msg VARCHAR2(200); BEGIN
    pr_register_case('TRIG001','Criminal',DATE '2015-01-01',1,
        'Indian Penal Code','302','Trigger test case',2,v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);
END;
/

PROMPT === Verify audit log entries ===
SELECT history_id, case_id, action, old_value, new_value,
       TO_CHAR(changed_at,'DD-MON-YYYY HH24:MI') AS changed_at
  FROM tbl_case_history
 ORDER BY history_id DESC
 FETCH FIRST 10 ROWS ONLY;

PROMPT === Test trg_long_pending_alert ===
-- Update a case that was filed in 2010 to trigger the alert
BEGIN
    UPDATE tbl_cases SET status = 'Hearing'
     WHERE filing_date < DATE '2015-01-01'
       AND status = 'Filed'
       AND ROWNUM = 1;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Update done - check tbl_alerts');
END;
/

PROMPT === Check alerts generated ===
SELECT alert_id, case_id, alert_type, severity, message, status
  FROM tbl_alerts
 ORDER BY alert_id;
