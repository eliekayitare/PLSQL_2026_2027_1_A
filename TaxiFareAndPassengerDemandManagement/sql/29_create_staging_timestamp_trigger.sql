
-- ============================================================
-- TAXI FARE AND PASSENGER DEMAND MANAGEMENT SYSTEM
-- SCRIPT: 29_create_staging_timestamp_trigger.sql
-- PURPOSE: Automatically maintain staging processing timestamps
-- ============================================================

CREATE OR REPLACE TRIGGER TRG_SET_STAGING_PROCESSED_AT

BEFORE INSERT OR UPDATE OF PROCESS_STATUS
ON STG_TAXI_TRIPS

FOR EACH ROW

BEGIN

    -- CASE 1: A new staging record is inserted.
    IF INSERTING THEN

        IF :NEW.PROCESS_STATUS = 'PENDING' THEN

            :NEW.PROCESSED_AT := NULL;

        ELSIF :NEW.PROCESS_STATUS IN (
            'ACCEPTED', 'REJECTED'
        ) THEN

            :NEW.PROCESSED_AT := SYSTIMESTAMP;

        END IF;

    -- CASE 2: An existing record changes status.
    ELSIF UPDATING THEN

        IF :OLD.PROCESS_STATUS <> :NEW.PROCESS_STATUS THEN

            -- Reset the timestamp when returning to PENDING.
            IF :NEW.PROCESS_STATUS = 'PENDING' THEN

                :NEW.PROCESSED_AT := NULL;

            -- Record the processing time automatically.
            ELSIF :NEW.PROCESS_STATUS IN (
                'ACCEPTED', 'REJECTED'
            ) THEN

                :NEW.PROCESSED_AT := SYSTIMESTAMP;

            END IF;

        END IF;

    END IF;

END TRG_SET_STAGING_PROCESSED_AT;
/

-- ============================================================
-- VERIFY THE TRIGGER
-- ============================================================

SELECT
    TRIGGER_NAME,
    TRIGGER_TYPE,
    TRIGGERING_EVENT,
    TABLE_NAME,
    STATUS
FROM USER_TRIGGERS
WHERE TRIGGER_NAME = 'TRG_SET_STAGING_PROCESSED_AT';


-- Verify compilation status.
SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'TRG_SET_STAGING_PROCESSED_AT';


-- Check compilation errors.
SELECT
    NAME,
    TYPE,
    LINE,
    POSITION,
    TEXT
FROM USER_ERRORS
WHERE NAME = 'TRG_SET_STAGING_PROCESSED_AT'
ORDER BY SEQUENCE;
