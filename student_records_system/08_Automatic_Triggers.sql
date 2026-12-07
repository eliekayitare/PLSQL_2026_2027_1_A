
-- =========================================================
-- STEP 8: AUTOMATIC TRIGGERS
-- Student Registration and Academic Records Management
-- Student ID: 28838
-- =========================================================

-- 1. Audit when a new exam result is inserted
CREATE OR REPLACE TRIGGER TRG_RESULT_INSERT_AUDIT
AFTER INSERT ON EXAM_RESULTS
FOR EACH ROW
BEGIN
    INSERT INTO AUDIT_LOG (USER_ID, ACTION)
    VALUES (
        3,
        'NEW RESULT: Student ' || :NEW.STUDENT_ID ||
        ', Exam ' || :NEW.EXAM_ID ||
        ', Marks ' || :NEW.MARKS
    );
END;
/

-- 2. Audit when an exam result is updated
CREATE OR REPLACE TRIGGER TRG_RESULT_UPDATE_AUDIT
AFTER UPDATE OF MARKS, REVIEW_STATUS ON EXAM_RESULTS
FOR EACH ROW
BEGIN
    INSERT INTO AUDIT_LOG (USER_ID, ACTION)
    VALUES (
        3,
        'RESULT UPDATED: Result ' || :NEW.RESULT_ID ||
        ', Marks ' || :OLD.MARKS || ' to ' || :NEW.MARKS ||
        ', Status ' || :OLD.REVIEW_STATUS ||
        ' to ' || :NEW.REVIEW_STATUS
    );
END;
/

-- 3. Audit when an exam result is deleted
CREATE OR REPLACE TRIGGER TRG_RESULT_DELETE_AUDIT
AFTER DELETE ON EXAM_RESULTS
FOR EACH ROW
BEGIN
    INSERT INTO AUDIT_LOG (USER_ID, ACTION)
    VALUES (
        3,
        'RESULT DELETED: Student ' || :OLD.STUDENT_ID ||
        ', Exam ' || :OLD.EXAM_ID ||
        ', Marks ' || :OLD.MARKS
    );
END;
/

-- 4. Audit when a user's account status changes
CREATE OR REPLACE TRIGGER TRG_USER_STATUS_AUDIT
AFTER UPDATE OF ACCOUNT_STATUS ON USERS
FOR EACH ROW
BEGIN
    IF :OLD.ACCOUNT_STATUS <> :NEW.ACCOUNT_STATUS THEN
        INSERT INTO AUDIT_LOG (USER_ID, ACTION)
        VALUES (
            :NEW.USER_ID,
            'ACCOUNT STATUS CHANGED: ' || :NEW.USERNAME ||
            ' from ' || :OLD.ACCOUNT_STATUS ||
            ' to ' || :NEW.ACCOUNT_STATUS
        );
    END IF;
END;
/

-- Display all triggers created
SELECT TRIGGER_NAME,
       TABLE_NAME,
       TRIGGERING_EVENT,
       STATUS
FROM USER_TRIGGERS
ORDER BY TABLE_NAME, TRIGGER_NAME;

script output:


TRIGGER_NAME                                                                                                                     TRIGGERING_EVENT                                                                                                                                                                                                                                       TABLE_NAME                                                                                                                       STATUS  
-------------------------------------------------------------------------------------------------------------------------------- ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ -------------------------------------------------------------------------------------------------------------------------------- --------
TRG_RESULT_DELETE_AUDIT                                                                                                          DELETE                                                                                                                                                                                                                                                 EXAM_RESULTS                                                                                                                     ENABLED 
TRG_RESULT_INSERT_AUDIT                                                                                                          INSERT                                                                                                                                                                                                                                                 EXAM_RESULTS                                                                                                                     ENABLED 
TRG_RESULT_UPDATE_AUDIT                                                                                                          UPDATE                                                                                                                                                                                                                                                 EXAM_RESULTS                                                                                                                     ENABLED 
TRG_USER_STATUS_AUDIT                                                                                                            UPDATE                                                                                                                                                                                                                                                 USERS                                                                                                                            ENABLED 

