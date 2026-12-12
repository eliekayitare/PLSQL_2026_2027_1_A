
-- ============================================================
-- RWANDA HOUSEHOLD POVERTY AND SOCIAL SUPPORT MONITORING SYSTEM
-- FILE: _05_triggers.sql
-- PURPOSE: Automatically record important system activities
-- ============================================================


-- ============================================================
-- TRIGGER 1: HOUSEHOLD REGISTRATION
-- Event: A new household is inserted.
-- Action: Automatically record household registration.
-- ============================================================

CREATE OR REPLACE TRIGGER TRG_PM_HOUSEHOLD_AUDIT
AFTER INSERT ON PM_HOUSEHOLDS
FOR EACH ROW

DECLARE
    v_user_id PM_SYSTEM_USERS.USER_ID%TYPE;

BEGIN

    -- Get the current application user
    v_user_id := PM_SECURITY_PKG.get_current_user();

    IF v_user_id IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20101,
            'Household registration requires an authenticated application user.'
        );
    END IF;

    INSERT INTO PM_ACTIVITY_LOG (
        USER_ID,
        ACTION_TYPE,
        TABLE_NAME,
        RECORD_ID,
        ACTION_DETAILS
    )
    VALUES (
        v_user_id,
        'REGISTER_HOUSEHOLD',
        'PM_HOUSEHOLDS',
        :NEW.HHID,
        'Household automatically registered. District ID: '
            || TO_CHAR(:NEW.DISTRICT_ID)
    );

END;
/

-- ============================================================
-- TRIGGER 2: HOUSEHOLD ASSESSMENT
-- Events:
--   1. A new assessment is inserted.
--   2. An assessment eligibility decision is updated.
-- Action: Automatically record the assessment activity.
-- ============================================================

CREATE OR REPLACE TRIGGER TRG_PM_ASSESSMENT_AUDIT
AFTER INSERT OR UPDATE OF ELIGIBILITY_STATUS
ON PM_HOUSEHOLD_ASSESSMENTS
FOR EACH ROW

DECLARE
    v_user_id PM_SYSTEM_USERS.USER_ID%TYPE;

BEGIN

    v_user_id := PM_SECURITY_PKG.get_current_user();

    IF v_user_id IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20102,
            'Assessment activity requires an authenticated application user.'
        );
    END IF;

    IF INSERTING THEN

        INSERT INTO PM_ACTIVITY_LOG (
            USER_ID,
            ACTION_TYPE,
            TABLE_NAME,
            RECORD_ID,
            ACTION_DETAILS
        )
        VALUES (
            v_user_id,
            'RECORD_ASSESSMENT',
            'PM_HOUSEHOLD_ASSESSMENTS',
            TO_CHAR(:NEW.ASSESSMENT_ID),
            'New assessment for household: ' || :NEW.HHID
                || '; Eligibility decision: '
                || :NEW.ELIGIBILITY_STATUS
        );

    ELSIF UPDATING THEN

        IF NVL(:OLD.ELIGIBILITY_STATUS, 'UNKNOWN')
           <> NVL(:NEW.ELIGIBILITY_STATUS, 'UNKNOWN') THEN

            INSERT INTO PM_ACTIVITY_LOG (
                USER_ID,
                ACTION_TYPE,
                TABLE_NAME,
                RECORD_ID,
                ACTION_DETAILS
            )
            VALUES (
                v_user_id,
                'UPDATE_ASSESSMENT_DECISION',
                'PM_HOUSEHOLD_ASSESSMENTS',
                TO_CHAR(:NEW.ASSESSMENT_ID),
                'Household: ' || :NEW.HHID
                    || '; Previous decision: '
                    || NVL(:OLD.ELIGIBILITY_STATUS, 'UNKNOWN')
                    || '; New decision: '
                    || NVL(:NEW.ELIGIBILITY_STATUS, 'UNKNOWN')
            );

        END IF;

    END IF;

END;
/

-- ============================================================
-- TRIGGER 3: SOCIAL ASSISTANCE REGISTRATION
-- Event: A new social assistance record is inserted.
-- Action: Automatically record assistance registration.
-- ============================================================

CREATE OR REPLACE TRIGGER TRG_PM_ASSISTANCE_AUDIT
AFTER INSERT ON PM_SOCIAL_ASSISTANCE
FOR EACH ROW

DECLARE
    v_user_id PM_SYSTEM_USERS.USER_ID%TYPE;

BEGIN

    v_user_id := PM_SECURITY_PKG.get_current_user();

    IF v_user_id IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20103,
            'Assistance registration requires an authenticated application user.'
        );
    END IF;

    INSERT INTO PM_ACTIVITY_LOG (
        USER_ID,
        ACTION_TYPE,
        TABLE_NAME,
        RECORD_ID,
        ACTION_DETAILS
    )
    VALUES (
        v_user_id,
        'REGISTER_ASSISTANCE',
        'PM_SOCIAL_ASSISTANCE',
        TO_CHAR(:NEW.ASSISTANCE_ID),
        'Assistance registered for household: ' || :NEW.HHID
            || '; Assistance type ID: '
            || TO_CHAR(:NEW.ASSISTANCE_TYPE_ID)
            || '; Amount: ' || TO_CHAR(:NEW.AMOUNT_PROVIDED)
            || '; Date: '
            || TO_CHAR(:NEW.DATE_PROVIDED, 'DD-MON-YYYY')
    );

END;
/

-- ============================================================
-- TRIGGER 4: ASSISTANCE STATUS UPDATE
-- Event: Assistance status changes.
-- Action: Automatically record old and new status.
-- ============================================================

CREATE OR REPLACE TRIGGER TRG_PM_ASSISTANCE_STATUS_AUDIT
AFTER UPDATE OF ASSISTANCE_STATUS
ON PM_SOCIAL_ASSISTANCE
FOR EACH ROW

DECLARE
    v_user_id PM_SYSTEM_USERS.USER_ID%TYPE;

BEGIN

    -- Only log an actual status change
    IF NVL(:OLD.ASSISTANCE_STATUS, 'UNKNOWN')
       <> NVL(:NEW.ASSISTANCE_STATUS, 'UNKNOWN') THEN

        v_user_id := PM_SECURITY_PKG.get_current_user();

        IF v_user_id IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20104,
                'Assistance status update requires an authenticated application user.'
            );
        END IF;

        INSERT INTO PM_ACTIVITY_LOG (
            USER_ID,
            ACTION_TYPE,
            TABLE_NAME,
            RECORD_ID,
            ACTION_DETAILS
        )
        VALUES (
            v_user_id,
            'UPDATE_ASSISTANCE_STATUS',
            'PM_SOCIAL_ASSISTANCE',
            TO_CHAR(:NEW.ASSISTANCE_ID),
            'Household: ' || :NEW.HHID
                || '; Previous status: '
                || NVL(:OLD.ASSISTANCE_STATUS, 'UNKNOWN')
                || '; New status: '
                || NVL(:NEW.ASSISTANCE_STATUS, 'UNKNOWN')
        );

    END IF;

END;
/

-- ============================================================
-- CHECK TRIGGER COMPILATION
-- ============================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;

SAVEPOINT BEFORE_TRIGGER_TEST;

DECLARE
    v_hhid VARCHAR2(30) := 'TRG_TEST_20261212';

    v_assessment_id NUMBER;
    v_assistance_id NUMBER;
    v_type_id NUMBER;

    v_household_logs NUMBER;
    v_assessment_logs NUMBER;
    v_assistance_logs NUMBER;
    v_status_logs NUMBER;

BEGIN
    -- Set authorized application user
    PM_SECURITY_PKG.set_current_user('USR002');

    -- 1. Test household trigger
    INSERT INTO PM_HOUSEHOLDS (
        HHID,
        DISTRICT_ID
    )
    VALUES (
        v_hhid,
        1
    );

    -- 2. Test assessment trigger
    INSERT INTO PM_HOUSEHOLD_ASSESSMENTS (
        HHID,
        ASSESSED_BY,
        ASSESSMENT_DATE,
        ELIGIBILITY_STATUS,
        ASSESSMENT_NOTES
    )
    VALUES (
        v_hhid,
        'USR002',
        SYSDATE,
        'ELIGIBLE',
        'Temporary trigger test'
    );

    SELECT ASSESSMENT_ID
    INTO v_assessment_id
    FROM PM_HOUSEHOLD_ASSESSMENTS
    WHERE HHID = v_hhid;

    -- Find an active assistance type
    SELECT MIN(ASSISTANCE_TYPE_ID)
    INTO v_type_id
    FROM PM_ASSISTANCE_TYPES
    WHERE TYPE_STATUS = PM_CONSTANTS_PKG.c_type_active;

    IF v_type_id IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20110,
            'No active assistance type is available for testing.'
        );
    END IF;

    -- 3. Test assistance registration trigger
    INSERT INTO PM_SOCIAL_ASSISTANCE (
        HHID,
        ASSESSMENT_ID,
        ASSISTANCE_TYPE_ID,
        DATE_PROVIDED,
        REGISTERED_BY,
        AMOUNT_PROVIDED,
        ASSISTANCE_STATUS,
        NOTES
    )
    VALUES (
        v_hhid,
        v_assessment_id,
        v_type_id,
        SYSDATE,
        'USR002',
        10000,
        PM_CONSTANTS_PKG.c_assistance_provided,
        'Temporary trigger test'
    );

    SELECT ASSISTANCE_ID
    INTO v_assistance_id
    FROM PM_SOCIAL_ASSISTANCE
    WHERE HHID = v_hhid;

    -- 4. Test assistance status trigger
    UPDATE PM_SOCIAL_ASSISTANCE
    SET ASSISTANCE_STATUS =
        PM_CONSTANTS_PKG.c_assistance_cancelled
    WHERE ASSISTANCE_ID = v_assistance_id;

    -- Count each trigger's activity log
    SELECT COUNT(*) INTO v_household_logs
    FROM PM_ACTIVITY_LOG
    WHERE ACTION_TYPE = 'REGISTER_HOUSEHOLD'
      AND TABLE_NAME = 'PM_HOUSEHOLDS'
      AND RECORD_ID = v_hhid;

    SELECT COUNT(*) INTO v_assessment_logs
    FROM PM_ACTIVITY_LOG
    WHERE ACTION_TYPE = 'RECORD_ASSESSMENT'
      AND TABLE_NAME = 'PM_HOUSEHOLD_ASSESSMENTS'
      AND RECORD_ID = TO_CHAR(v_assessment_id);

    SELECT COUNT(*) INTO v_assistance_logs
    FROM PM_ACTIVITY_LOG
    WHERE ACTION_TYPE = 'REGISTER_ASSISTANCE'
      AND TABLE_NAME = 'PM_SOCIAL_ASSISTANCE'
      AND RECORD_ID = TO_CHAR(v_assistance_id);

    SELECT COUNT(*) INTO v_status_logs
    FROM PM_ACTIVITY_LOG
    WHERE ACTION_TYPE = 'UPDATE_ASSISTANCE_STATUS'
      AND TABLE_NAME = 'PM_SOCIAL_ASSISTANCE'
      AND RECORD_ID = TO_CHAR(v_assistance_id);

    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE('FOUR TRIGGER TEST RESULTS');
    DBMS_OUTPUT.PUT_LINE('================================');

    DBMS_OUTPUT.PUT_LINE('Household trigger: ' || v_household_logs);
    DBMS_OUTPUT.PUT_LINE('Assessment trigger: ' || v_assessment_logs);
    DBMS_OUTPUT.PUT_LINE('Assistance trigger: ' || v_assistance_logs);
    DBMS_OUTPUT.PUT_LINE('Status trigger: ' || v_status_logs);

    IF v_household_logs = 1
       AND v_assessment_logs = 1
       AND v_assistance_logs = 1
       AND v_status_logs = 1 THEN

        DBMS_OUTPUT.PUT_LINE('SUCCESS: ALL FOUR TRIGGERS PASSED.');

    ELSE
        DBMS_OUTPUT.PUT_LINE('FAILED: CHECK THE TRIGGER RESULTS.');
    END IF;

    -- Undo only the temporary trigger test
    ROLLBACK TO BEFORE_TRIGGER_TEST;

    DBMS_OUTPUT.PUT_LINE('Temporary test records removed.');

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO BEFORE_TRIGGER_TEST;
        RAISE;
END;
/