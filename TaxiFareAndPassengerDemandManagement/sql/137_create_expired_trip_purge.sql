-- ============================================================
-- SCRIPT: 137_create_expired_trip_purge.sql
-- PURPOSE: Remove expired recycle-bin entries.
--
-- This is an internal maintenance procedure.
-- Do not grant it to website users.
-- ============================================================

CREATE OR REPLACE PROCEDURE prc_purge_taxi_trip_recycle (
    p_recycle_id IN NUMBER DEFAULT NULL
)
AUTHID DEFINER
IS
BEGIN
    SAVEPOINT taxi_purge_entry;

    BEGIN
        FOR entry IN (
            SELECT
                recycle_id,
                trip_id,
                staging_id
            FROM taxi_trip_recycle_bin
            WHERE expires_at <= SYSTIMESTAMP
              AND (
                    p_recycle_id IS NULL
                    OR recycle_id = p_recycle_id
                  )
            FOR UPDATE SKIP LOCKED
        )
        LOOP
            DELETE FROM taxi_trip_recycle_bin
            WHERE recycle_id = entry.recycle_id
              AND expires_at <= SYSTIMESTAMP;

            IF SQL%ROWCOUNT = 1 THEN
                INSERT INTO audit_log (
                    audit_id,
                    user_id,
                    db_username,
                    action_type,
                    table_name,
                    record_id,
                    old_values,
                    new_values
                )
                VALUES (
                    seq_audit_log.NEXTVAL,
                    NULL,
                    SYS_CONTEXT('USERENV', 'SESSION_USER'),
                    'TRIP_BIN_PURGED',
                    'TAXI_TRIPS',
                    TO_CHAR(entry.trip_id),
                    TO_CLOB(
                        'RECYCLE_ID=' || TO_CHAR(entry.recycle_id)
                    ),
                    NULL
                );
            END IF;
        END LOOP;

    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO taxi_purge_entry;
            RAISE;
    END;
END prc_purge_taxi_trip_recycle;
/

SHOW ERRORS PROCEDURE prc_purge_taxi_trip_recycle